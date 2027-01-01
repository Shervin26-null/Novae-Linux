#!/usr/bin/python3 -I
"""Restricted Polkit entry point. Never run the GUI with elevated privileges."""
import hashlib
import ipaddress
import json
import os
import re
import subprocess
import sys

CLI = '/usr/bin/flamewall'
ENV = {'PATH': '/usr/bin', 'LC_ALL': 'C', 'HOME': '/root'}


def invoke(*args):
    result = subprocess.run([CLI, *args], env=ENV, text=True, stdin=subprocess.DEVNULL,
                            capture_output=True, timeout=60, cwd='/')
    if result.returncode:
        raise RuntimeError((result.stderr or result.stdout or 'Flamewall failed').strip())
    return result.stdout.strip()


def snapshot():
    status = invoke('status', 'numbered')
    if not status.startswith(('Status: active', 'Status: inactive')):
        raise RuntimeError('Unrecognized firewall status')
    active = status.startswith('Status: active')
    rules = []
    for line in status.splitlines():
        match = re.fullmatch(r'\[\s*(\d+)\]\s+(.+)', line)
        if match:
            rules.append({'number': int(match[1]), 'text': match[2]})
    return dict(active=active, rules=rules, digest=hashlib.sha256(status.encode()).hexdigest(),
                saved='' if active else invoke('show', 'added'))


def number(text):
    if not re.fullmatch('[1-9][0-9]{0,4}', text) or int(text) > 65535:
        raise ValueError('Expected a number from 1 to 65535')
    return int(text)


def plan(args):
    match args:
        case ['status']:
            return []
        case ['enable' | 'disable' as action]:
            return ['--force', action]
        case ['add', 'allow' | 'deny' | 'reject' | 'limit' as action, 'in' | 'out' as direction,
              'tcp' | 'udp' as protocol, port, address]:
            number(port)
            if action == 'limit' and (direction != 'in' or protocol != 'tcp'):
                raise ValueError('Rate limiting requires incoming TCP')
            if address != 'any':
                if '%' in address or len(address) > 64:
                    raise ValueError('Use a numeric address or CIDR network')
                address = str(ipaddress.ip_network(address, strict=True))
            src, dst = (address, 'any') if direction == 'in' else ('any', address)
            return [action, direction, 'proto', protocol, 'from', src, 'to', dst, 'port', port]
        case ['delete', index, digest]:
            n = number(index)
            current = snapshot()
            if current['digest'] != digest or not any(r['number'] == n for r in current['rules']):
                raise ValueError('Rules changed. Refresh and review the selection.')
            return ['--force', 'delete', index]
        case _:
            raise ValueError('Invalid Flamewall operation')


def main():
    if os.geteuid() != 0:
        raise PermissionError('Administrator authorization required')
    command = plan(sys.argv[1:])
    message = invoke(*command) if command else ''
    print(json.dumps({**snapshot(), 'message': message}))


if __name__ == '__main__':
    try:
        main()
    except (ValueError, RuntimeError, OSError, subprocess.SubprocessError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
