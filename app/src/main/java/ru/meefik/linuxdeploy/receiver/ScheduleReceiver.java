package ru.meefik.linuxdeploy.receiver;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

import ru.meefik.linuxdeploy.EnvUtils;
import ru.meefik.linuxdeploy.ScheduleManager;

public class ScheduleReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        String a = intent.getAction();
        if (a == null) return;
        if (Intent.ACTION_BOOT_COMPLETED.equals(a)) {
            ScheduleManager.rearm(context);
            return;
        }
        if (ScheduleManager.ACTION_START.equals(a)) EnvUtils.execService(context, "native-up", null);
        else if (ScheduleManager.ACTION_STOP.equals(a)) EnvUtils.execService(context, "native-down", null);
        ScheduleManager.rearm(context); // next day
    }
}
