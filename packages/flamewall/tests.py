#!/usr/bin/env python3
"""Exercise the actual staged CLI parser and Manager allowlist without host changes."""
import gettext
import sys
import unittest
from unittest.mock import patch
from pathlib import Path

import manage

sys.path.insert(0, str(Path('stage/usr/lib/flamewall').resolve()))
import flamewall.common as common
from flamewall.frontend import parse_command
gettext.install('flamewall')


class FirewallTests(unittest.TestCase):
    def test_paths(self):
        self.assertTrue(common.do_checks)
        self.assertEqual(common.programName, 'flamewall')
        self.assertEqual(common.state_dir, '/usr/lib/flamewall')
        self.assertEqual(common.share_dir, '/usr/share/flamewall')
        self.assertIn('ENABLED=no', Path('stage/etc/flamewall/flamewall.conf').read_text())
        self.assertIn('IPT_SYSCTL=/etc/flamewall/sysctl.conf',Path('stage/etc/default/flamewall').read_text())
        for rel in ('etc/default/flamewall', 'etc/flamewall/user.rules', 'etc/flamewall/user6.rules',
                    'usr/lib/flamewall/flamewall-init-functions'):
            self.assertTrue(Path('stage',rel).is_file())

    def test_valid(self):
        for verb in ['allow','deny','reject','limit']:
            for address in ['any','192.0.2.0/24','2001:db8::1']:
                args = manage.plan(['add',verb,'in','tcp','443',address])
                parsed = parse_command(['flamewall','--dry-run',*args])
                self.assertTrue(parsed.dryrun)
        for args in [['enable'], ['disable'], ['add','deny','out','udp','53','any']]:
            self.assertTrue(parse_command(['flamewall','--dry-run',*manage.plan(args)]).dryrun)

    def test_invalid(self):
        for args in [[], ['reset'], ['status','--force'], ['enable','now'], ['show','raw'],
                     ['add','limit','out','udp','53','any'], ['add','deny','in','tcp','0','any'],
                     ['add','allow','in','udp','65536','any'], ['add','allow','in','tcp','22','example.com'],
                     ['add','allow','in','tcp','22','192.0.2.1/24'], ['add','allow','out','tcp','22','--force']]:
            with self.assertRaises(ValueError):
                manage.plan(args)

    @patch.object(manage, 'invoke', return_value='Status: active\n[ 1] 443/tcp ALLOW IN Anywhere')
    def test_stale_selection(self, invoke):
        snap = manage.snapshot()
        self.assertEqual(manage.plan(['delete','1',snap['digest']]), ['--force','delete','1'])
        self.assertTrue(parse_command(['flamewall','--dry-run','--force','delete','1']).force)
        invoke.return_value = 'Status: active\n[ 1] 80/tcp ALLOW IN Anywhere'
        with self.assertRaises(ValueError):
            manage.plan(['delete','1',snap['digest']])

    @patch.object(manage,'invoke',side_effect=['Status: inactive','flamewall allow 443/tcp'])
    def test_inactive(self, invoke):
        result = manage.snapshot()
        self.assertFalse(result['active'])
        self.assertIn('443',result['saved'])


if __name__ == '__main__':
    unittest.main()
