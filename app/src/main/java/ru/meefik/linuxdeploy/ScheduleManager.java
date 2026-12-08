package ru.meefik.linuxdeploy;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;

import java.util.Calendar;

import ru.meefik.linuxdeploy.receiver.ScheduleReceiver;

/** Daily scheduled Start / Stop of the container + native desktop. Times are "HH:MM", empty = off. */
public class ScheduleManager {
    public static final String ACTION_START = "ru.meefik.linuxdeploy.SCHEDULE_START";
    public static final String ACTION_STOP = "ru.meefik.linuxdeploy.SCHEDULE_STOP";

    private static SharedPreferences sp(Context c) {
        return c.getSharedPreferences("ld_schedule", Context.MODE_PRIVATE);
    }

    public static String get(Context c, String key) {
        return sp(c).getString(key, "");
    }

    public static void set(Context c, String start, String stop) {
        sp(c).edit().putString("start", start).putString("stop", stop).apply();
        rearm(c);
    }

    /** Parses "HH:MM"; returns minutes since midnight or -1. */
    static int parse(String s) {
        if (s == null) return -1;
        String[] p = s.trim().split(":");
        if (p.length != 2) return -1;
        try {
            int h = Integer.parseInt(p[0].trim()), m = Integer.parseInt(p[1].trim());
            if (h < 0 || h > 23 || m < 0 || m > 59) return -1;
            return h * 60 + m;
        } catch (NumberFormatException e) {
            return -1;
        }
    }

    public static void rearm(Context c) {
        arm(c, ACTION_START, parse(get(c, "start")), 1);
        arm(c, ACTION_STOP, parse(get(c, "stop")), 2);
    }

    private static void arm(Context c, String action, int minutes, int code) {
        AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        Intent i = new Intent(c, ScheduleReceiver.class).setAction(action);
        PendingIntent pi = PendingIntent.getBroadcast(c, code, i, PendingIntent.FLAG_UPDATE_CURRENT);
        am.cancel(pi);
        if (minutes < 0) return;
        Calendar t = Calendar.getInstance();
        t.set(Calendar.HOUR_OF_DAY, minutes / 60);
        t.set(Calendar.MINUTE, minutes % 60);
        t.set(Calendar.SECOND, 0);
        t.set(Calendar.MILLISECOND, 0);
        if (t.getTimeInMillis() <= System.currentTimeMillis() + 1000) t.add(Calendar.DAY_OF_YEAR, 1);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t.getTimeInMillis(), pi);
        } else {
            am.setExact(AlarmManager.RTC_WAKEUP, t.getTimeInMillis(), pi);
        }
    }
}
