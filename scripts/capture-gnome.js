// Only loaded by the ephemeral GNOME capture user, never installed on Novae.
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import Shell from 'gi://Shell';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class Capture extends Extension {
    enable() {
        this.timer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 200, () => {
            if (!this.busy) this.takeFrame().catch(error => console.error(error));
            return GLib.SOURCE_CONTINUE;
        });
    }

    async takeFrame() {
        for (const name of ['overview', 'desktop', 'welcome']) {
            const request = Gio.File.new_for_path('/frames/' + name + '.request');
            if (!request.query_exists(null)) continue;
            this.busy = true;
            const target = Gio.File.new_for_path('/frames/' + name + '.png');
            const stream = target.replace(null, false, Gio.FileCreateFlags.NONE, null);
            try {
                await new Shell.Screenshot().screenshot(false, stream);
            } finally {
                stream.close(null);
                request.delete(null);
                this.busy = false;
            }
        }
    }

    disable() {
        GLib.Source.remove(this.timer);
    }
}
