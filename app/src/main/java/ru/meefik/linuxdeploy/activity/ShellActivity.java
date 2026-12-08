package ru.meefik.linuxdeploy.activity;

import android.app.AlertDialog;
import android.content.Intent;
import android.content.pm.ShortcutInfo;
import android.content.pm.ShortcutManager;
import android.graphics.Color;
import android.graphics.drawable.Icon;
import android.os.Build;
import android.widget.Toast;
import android.graphics.Typeface;
import android.os.Bundle;
import android.text.InputType;
import android.view.KeyEvent;
import android.view.inputmethod.EditorInfo;
import android.widget.Button;
import android.widget.EditText;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;

import java.io.BufferedReader;
import java.io.DataOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.InputStreamReader;

import ru.meefik.linuxdeploy.PrefStore;
import ru.meefik.linuxdeploy.R;
import ru.meefik.linuxdeploy.ScheduleManager;

/**
 * Native command shell for the running container. Each command runs as root (su) through
 * assets/native/shell-run.sh (chroot). The working directory is kept between commands.
 */
public class ShellActivity extends AppCompatActivity {
    private TextView out;
    private ScrollView scroll;
    private EditText input;

    @Override
    public void onCreate(Bundle b) {
        super.onCreate(b);
        PrefStore.setLocale(this);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.BLACK);
        HorizontalScrollView bar = new HorizontalScrollView(this);
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        bar.addView(row);
        addBtn(row, "Doctor", () -> runRoot("doctor"));
        addBtn(row, "Games", () -> startActivity(new Intent(this, GamesActivity.class)));
        addBtn(row, "Emulators", () -> run("bash /root/emu-setup.sh " + PrefStore.getUserName(this), "root"));
        addBtn(row, "Browsers", () -> run("bash /root/browser-setup.sh " + PrefStore.getUserName(this), "root"));
        addBtn(row, "Schedule", this::scheduleDialog);
        addBtn(row, "Pin Start", () -> pin("ld_start", "Start desktop", "ru.meefik.linuxdeploy.SHORTCUT_START", R.drawable.ic_play_arrow_24dp));
        addBtn(row, "Pin Stop", () -> pin("ld_stop", "Stop desktop", "ru.meefik.linuxdeploy.SHORTCUT_STOP", R.drawable.ic_stop_24dp));
        addBtn(row, "Wine+Box64", () -> run("bash /root/gaming-setup.sh " + PrefStore.getUserName(this), "root"));
        addBtn(row, "GNOME apps", () -> run("bash /root/gnome-apps.sh", "root"));
        addBtn(row, "GPU test", () -> run("vulkaninfo --summary 2>&1 | grep -E 'deviceName|driverName|apiVersion|ERROR' | head -6; glxinfo -B 2>&1 | grep -E 'renderer|OpenGL version' | head -3", null));
        addBtn(row, "Battery", () -> runRoot("battery"));
        addBtn(row, "Backup", () -> runRoot("backup"));
        addBtn(row, "Update", () -> run("apt-get update && apt-get -y upgrade", "root"));
        addBtn(row, "Clean", () -> run("apt-get -y autoremove && apt-get clean && df -h / | tail -1", "root"));
        addBtn(row, "Fix DNS", () -> run("printf 'nameserver 8.8.8.8\\nnameserver 1.1.1.1\\n' > /etc/resolv.conf && echo dns fixed", "root"));
        addBtn(row, "Info", () -> run("uname -a; cat /etc/os-release | head -3; free -h | head -2; echo DISPLAY=$DISPLAY", null));
        addBtn(row, "Clear", () -> out.setText(""));
        root.addView(bar, new LinearLayout.LayoutParams(-1, -2));
        scroll = new ScrollView(this);
        out = new TextView(this);
        out.setTextColor(Color.rgb(200, 255, 200));
        out.setTypeface(Typeface.MONOSPACE);
        out.setTextSize(12);
        out.setTextIsSelectable(true);
        out.setPadding(16, 16, 16, 16);
        scroll.addView(out);
        input = new EditText(this);
        input.setHint("command (runs inside the container)");
        input.setTextColor(Color.WHITE);
        input.setHintTextColor(Color.GRAY);
        input.setTypeface(Typeface.MONOSPACE);
        input.setSingleLine(true);
        input.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        input.setImeOptions(EditorInfo.IME_ACTION_SEND);
        input.setOnEditorActionListener((v, actionId, ev) -> {
            if (actionId == EditorInfo.IME_ACTION_SEND
                    || (ev != null && ev.getKeyCode() == KeyEvent.KEYCODE_ENTER)) {
                String cmd = input.getText().toString();
                input.setText("");
                if (!cmd.trim().isEmpty()) run(cmd, null);
                return true;
            }
            return false;
        });
        root.addView(scroll, new LinearLayout.LayoutParams(-1, 0, 1f));
        root.addView(input, new LinearLayout.LayoutParams(-1, -2));
        setContentView(root);
        setTitle("Shell");
        append("Container shell. Start the container first, then type commands.\n");
    }

    private void append(final String s) {
        runOnUiThread(() -> {
            out.append(s);
            scroll.post(() -> scroll.fullScroll(ScrollView.FOCUS_DOWN));
        });
    }

    private void pin(String id, String label, String action, int icon) {
        if (Build.VERSION.SDK_INT < 26) {
            Toast.makeText(this, "Long-press the app icon and drag Start/Stop to the home screen", Toast.LENGTH_LONG).show();
            return;
        }
        ShortcutManager sm = getSystemService(ShortcutManager.class);
        if (sm == null || !sm.isRequestPinShortcutSupported()) {
            Toast.makeText(this, "Launcher does not support pinning: long-press the app icon and drag the shortcut", Toast.LENGTH_LONG).show();
            return;
        }
        Intent i = new Intent(action).setClass(this, ShortcutActivity.class);
        ShortcutInfo info = new ShortcutInfo.Builder(this, id).setShortLabel(label)
                .setIcon(Icon.createWithResource(this, icon)).setIntent(i).build();
        sm.requestPinShortcut(info, null);
    }

    private void scheduleDialog() {
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setPadding(40, 20, 40, 0);
        TextView t = new TextView(this);
        t.setText("Daily Start / Stop time, 24-hour HH:MM. Leave empty to turn off.");
        final EditText st = new EditText(this);
        st.setHint("Start, e.g. 07:30");
        st.setText(ScheduleManager.get(this, "start"));
        final EditText sp = new EditText(this);
        sp.setHint("Stop, e.g. 23:00");
        sp.setText(ScheduleManager.get(this, "stop"));
        box.addView(t); box.addView(st); box.addView(sp);
        new AlertDialog.Builder(this).setTitle("Schedule").setView(box)
                .setPositiveButton("Save", (d, w) -> {
                    ScheduleManager.set(this, st.getText().toString().trim(), sp.getText().toString().trim());
                    append("schedule saved: start='" + st.getText() + "' stop='" + sp.getText() + "'\n");
                })
                .setNegativeButton("Cancel", null).show();
    }

    private void addBtn(LinearLayout row, String label, Runnable r) {
        Button b = new Button(this);
        b.setText(label);
        b.setAllCaps(false);
        b.setOnClickListener(v -> r.run());
        row.addView(b);
    }

    private void runRoot(final String action) {
        append("# " + action + "\n");
        new Thread(() -> {
            try {
                File dir = new File(getFilesDir(), "native");
                Process p = new ProcessBuilder("su").redirectErrorStream(true).start();
                try (DataOutputStream os = new DataOutputStream(p.getOutputStream())) {
                    os.writeBytes("sh " + dir + "/tools-root.sh " + action + "\n");
                    os.writeBytes("exit\n");
                    os.flush();
                }
                BufferedReader r = new BufferedReader(new InputStreamReader(p.getInputStream(), "UTF-8"));
                String line;
                while ((line = r.readLine()) != null) append(line + "\n");
                p.waitFor();
            } catch (Exception e) {
                append("error: " + e.getMessage() + "\n");
            }
        }).start();
    }

    private void run(final String cmd, final String asUser) {
        append("$ " + cmd + "\n");
        new Thread(() -> {
            try {
                File dir = new File(getFilesDir(), "native");
                try (FileOutputStream f = new FileOutputStream(new File(dir, "cmd.txt"))) {
                    f.write((cmd + "\n").getBytes("UTF-8"));
                }
                Process p = new ProcessBuilder("su").redirectErrorStream(true).start();
                try (DataOutputStream os = new DataOutputStream(p.getOutputStream())) {
                    os.writeBytes("sh " + dir + "/shell-run.sh '" + (asUser != null ? asUser : PrefStore.getUserName(this)) + "'\n");
                    os.writeBytes("exit\n");
                    os.flush();
                }
                InputStream in = p.getInputStream();
                BufferedReader r = new BufferedReader(new InputStreamReader(in, "UTF-8"));
                String line;
                while ((line = r.readLine()) != null) append(line + "\n");
                p.waitFor();
            } catch (Exception e) {
                append("error: " + e.getMessage() + "\n");
            }
        }).start();
    }

    @Override
    public void setTheme(int resId) {
        super.setTheme(PrefStore.getTheme(this));
    }
}
