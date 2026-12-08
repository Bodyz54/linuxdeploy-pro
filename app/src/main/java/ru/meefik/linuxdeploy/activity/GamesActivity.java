package ru.meefik.linuxdeploy.activity;

import android.app.AlertDialog;
import android.content.Context;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.os.Bundle;
import android.view.Gravity;
import android.widget.ArrayAdapter;
import android.widget.Button;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.Spinner;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AppCompatActivity;

import java.io.BufferedReader;
import java.io.DataOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStreamReader;
import java.util.ArrayList;
import java.util.List;

import ru.meefik.linuxdeploy.EnvUtils;
import ru.meefik.linuxdeploy.PrefStore;

/**
 * Game library: lists .exe files found in the container (Games/Desktop/Downloads) and launches each
 * with its own Box64 preset, DXVK on/off and extra environment (Wine + Box64 must be installed).
 */
public class GamesActivity extends AppCompatActivity {
    private static final String[] PRESETS = {"Stable", "Balanced", "Fast"};
    private final List<String> games = new ArrayList<>();
    private ArrayAdapter<String> adapter;
    private TextView status;

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        EnvUtils.prepareNative(this);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.BLACK);
        Button refresh = new Button(this);
        refresh.setText("Refresh list");
        refresh.setOnClickListener(v -> refresh());
        status = new TextView(this);
        status.setTextColor(Color.LTGRAY);
        status.setPadding(24, 12, 24, 12);
        status.setGravity(Gravity.START);
        ListView lv = new ListView(this);
        adapter = new ArrayAdapter<String>(this, android.R.layout.simple_list_item_1, games) {
            @Override
            public android.view.View getView(int pos, android.view.View cv, android.view.ViewGroup parent) {
                TextView t = (TextView) super.getView(pos, cv, parent);
                t.setTextColor(Color.WHITE);
                t.setTextSize(14);
                return t;
            }
        };
        lv.setAdapter(adapter);
        lv.setOnItemClickListener((p, v, pos, id) -> options(games.get(pos)));
        root.addView(refresh);
        root.addView(status);
        root.addView(lv, new LinearLayout.LayoutParams(-1, 0, 1f));
        setContentView(root);
        setTitle("Games");
        status.setText("Put .exe games in ~/Games inside the container. Tap a game to launch or tune it.");
        refresh();
    }

    private SharedPreferences sp() {
        return getSharedPreferences("ld_games", Context.MODE_PRIVATE);
    }

    private String su(String script) throws Exception {
        Process p = new ProcessBuilder("su").redirectErrorStream(true).start();
        try (DataOutputStream os = new DataOutputStream(p.getOutputStream())) {
            os.writeBytes(script + "\nexit\n");
            os.flush();
        }
        StringBuilder sb = new StringBuilder();
        try (BufferedReader r = new BufferedReader(new InputStreamReader(p.getInputStream(), "UTF-8"))) {
            String l;
            while ((l = r.readLine()) != null) sb.append(l).append('\n');
        }
        p.waitFor();
        return sb.toString();
    }

    private void refresh() {
        new Thread(() -> {
            try {
                File dir = new File(getFilesDir(), "native");
                String out = su("sh " + dir + "/games-list.sh '" + PrefStore.getUserName(this) + "'");
                final List<String> found = new ArrayList<>();
                for (String l : out.split("\n")) if (l.toLowerCase().endsWith(".exe")) found.add(l.trim());
                runOnUiThread(() -> {
                    games.clear();
                    games.addAll(found);
                    adapter.notifyDataSetChanged();
                    status.setText(found.isEmpty()
                            ? "No .exe found. Copy games into ~/Games inside the container, then Refresh."
                            : found.size() + " game(s). Tap to launch or tune.");
                });
            } catch (Exception e) {
                runOnUiThread(() -> status.setText("error: " + e.getMessage()));
            }
        }).start();
    }

    private void options(final String path) {
        new AlertDialog.Builder(this).setTitle(path.substring(path.lastIndexOf('/') + 1))
                .setItems(new String[]{"Launch", "Settings for this game"}, (d, which) -> {
                    if (which == 0) launch(path); else settings(path);
                }).show();
    }

    private void settings(final String path) {
        final SharedPreferences s = sp();
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setPadding(40, 20, 40, 0);
        TextView t1 = new TextView(this);
        t1.setText("Box64 preset (Stable = slowest, safest)");
        final Spinner sp = new Spinner(this);
        sp.setAdapter(new ArrayAdapter<>(this, android.R.layout.simple_spinner_dropdown_item, PRESETS));
        sp.setSelection(s.getInt(path + "|preset", 1));
        final CheckBox dxvk = new CheckBox(this);
        dxvk.setText("Use DXVK (Direct3D -> Vulkan)");
        dxvk.setChecked(s.getBoolean(path + "|dxvk", true));
        TextView t2 = new TextView(this);
        t2.setText("Extra environment (VAR=value VAR2=value)");
        final EditText extra = new EditText(this);
        extra.setText(s.getString(path + "|extra", ""));
        extra.setSingleLine(true);
        box.addView(t1); box.addView(sp); box.addView(dxvk); box.addView(t2); box.addView(extra);
        new AlertDialog.Builder(this).setTitle("Game settings").setView(box)
                .setPositiveButton("Save", (d, w) -> s.edit()
                        .putInt(path + "|preset", sp.getSelectedItemPosition())
                        .putBoolean(path + "|dxvk", dxvk.isChecked())
                        .putString(path + "|extra", extra.getText().toString().replaceAll("[^A-Za-z0-9_= ./:,-]", ""))
                        .apply())
                .setNegativeButton("Cancel", null).show();
    }

    private void launch(final String path) {
        SharedPreferences s = sp();
        int preset = s.getInt(path + "|preset", 1);
        boolean dxvk = s.getBoolean(path + "|dxvk", true);
        String extra = s.getString(path + "|extra", "");
        String env;
        switch (preset) {
            case 0:
                env = "BOX64_DYNAREC_BIGBLOCK=0 BOX64_DYNAREC_STRONGMEM=2 BOX64_DYNAREC_SAFEFLAGS=2";
                break;
            case 2:
                env = "BOX64_DYNAREC_BIGBLOCK=3 BOX64_DYNAREC_STRONGMEM=0 BOX64_DYNAREC_SAFEFLAGS=0 BOX64_DYNAREC_FASTNAN=1 BOX64_DYNAREC_FASTROUND=1";
                break;
            default:
                env = "BOX64_DYNAREC_BIGBLOCK=1 BOX64_DYNAREC_STRONGMEM=1 BOX64_DYNAREC_SAFEFLAGS=1";
        }
        env += dxvk ? " WINEDLLOVERRIDES=d3d11,d3d10core,d3d9,dxgi=n,b" : " WINEDLLOVERRIDES=d3d11,d3d10core,d3d9,dxgi=b";
        String q = path.replace("'", "'\\''");
        final String cmd = "cd \"$(dirname '" + q + "')\"; nohup env " + env + " " + extra
                + " wine-game '" + q + "' >/tmp/game.log 2>&1 & disown; echo \"launched (log: /tmp/game.log)\"";
        new Thread(() -> {
            try {
                File dir = new File(getFilesDir(), "native");
                try (FileOutputStream f = new FileOutputStream(new File(dir, "cmd.txt"))) {
                    f.write((cmd + "\n").getBytes("UTF-8"));
                }
                final String out = su("sh " + dir + "/shell-run.sh '" + PrefStore.getUserName(this) + "'");
                runOnUiThread(() -> Toast.makeText(this, out.trim().isEmpty() ? "launched" : out.trim(), Toast.LENGTH_LONG).show());
            } catch (Exception e) {
                runOnUiThread(() -> Toast.makeText(this, "error: " + e.getMessage(), Toast.LENGTH_LONG).show());
            }
        }).start();
    }

    @Override
    public void setTheme(int resId) {
        super.setTheme(PrefStore.getTheme(this));
    }
}
