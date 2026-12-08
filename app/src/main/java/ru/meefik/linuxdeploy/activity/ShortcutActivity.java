package ru.meefik.linuxdeploy.activity;

import android.app.Activity;
import android.os.Bundle;
import android.widget.Toast;

import ru.meefik.linuxdeploy.EnvUtils;

/** Invisible activity behind the home-screen shortcuts: Start / Stop everything, then close. */
public class ShortcutActivity extends Activity {
    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        String a = getIntent().getAction();
        if ("ru.meefik.linuxdeploy.SHORTCUT_START".equals(a)) {
            EnvUtils.execService(this, "native-up", null);
            Toast.makeText(this, "Starting container + desktop...", Toast.LENGTH_SHORT).show();
        } else if ("ru.meefik.linuxdeploy.SHORTCUT_STOP".equals(a)) {
            EnvUtils.execService(this, "native-down", null);
            Toast.makeText(this, "Stopping...", Toast.LENGTH_SHORT).show();
        }
        finish();
    }
}
