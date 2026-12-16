package com.vaievem.teste.servidor;

import android.Manifest;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.content.pm.ServiceInfo;
import android.location.Location;
import android.location.LocationListener;
import android.location.LocationManager;
import android.media.RingtoneManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.IBinder;
import android.os.Looper;

import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.HashSet;
import java.util.Locale;
import java.util.Set;
import java.util.TimeZone;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * VAI E VEM teste v11 — servico em primeiro plano do profissional ONLINE.
 *
 * Sem Firebase/FCM configurado (nenhuma credencial inventada): enquanto o
 * profissional esta online, este servico busca ofertas compativeis no
 * servidor de TESTE a cada 15 s (listar_ofertas_profissional, que tambem
 * dispara o despacho automatico) e avisa com notificacao sonora/vibracao
 * mesmo com o app em segundo plano ou tela bloqueada. Com permissao de
 * localizacao, mantem a posicao fresca no servidor (requisito do despacho)
 * a cada ~20 s. Ficar offline (ou sair da conta) para o servico.
 *
 * A sessao (token do Supabase de teste) vem da ponte JS e fica em
 * SharedPreferences privadas do app; nunca e registrada em log.
 */
public class OfertasService extends Service {

    public static final String EXTRA_URL = "url";
    public static final String EXTRA_ANON = "anon";
    public static final String EXTRA_TOKEN = "token";
    public static final String EXTRA_REFRESH = "refresh";
    public static final String ACTION_STOP = "com.vaievem.teste.servidor.PARAR_OFERTAS";

    private static final String PREFS = "vai_e_vem_ofertas";
    private static final String CANAL_ONLINE = "online";
    private static final String CANAL_OFERTAS = "ofertas_v13";
    private static final int NOTIF_ONLINE = 1101;
    private static final int NOTIF_OFERTA = 1102;
    private static final long INTERVALO_BUSCA_MS = 15000L;
    private static final long INTERVALO_GPS_MS = 20000L;
    private static final Pattern RE_OFERTA_ID =
            Pattern.compile("\"oferta_id\"\\s*:\\s*\"([0-9a-fA-F-]{36})\"");

    static volatile boolean rodando = false;

    private HandlerThread thread;
    private Handler handler;
    private LocationManager locationManager;
    private LocationListener locationListener;
    private final Set<String> ofertasVistas = new HashSet<>();
    private boolean primeiraBusca = true;
    private long ultimoEnvioGps = 0L;

    @Override
    public IBinder onBind(Intent intent) { return null; }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        if (intent != null && ACTION_STOP.equals(intent.getAction())) {
            parar();
            return START_NOT_STICKY;
        }
        if (intent != null) {
            SharedPreferences.Editor e = prefs().edit();
            if (intent.hasExtra(EXTRA_URL)) e.putString("url", intent.getStringExtra(EXTRA_URL));
            if (intent.hasExtra(EXTRA_ANON)) e.putString("anon", intent.getStringExtra(EXTRA_ANON));
            if (intent.hasExtra(EXTRA_TOKEN)) e.putString("token", intent.getStringExtra(EXTRA_TOKEN));
            if (intent.hasExtra(EXTRA_REFRESH)) e.putString("refresh", intent.getStringExtra(EXTRA_REFRESH));
            e.apply();
        }
        criarCanais();
        try {
            Notification n = notificacaoOnline();
            if (Build.VERSION.SDK_INT >= 34) {
                int tipo = temLocalizacao()
                        ? ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
                        : ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC;
                startForeground(NOTIF_ONLINE, n, tipo);
            } else if (Build.VERSION.SDK_INT >= 29) {
                startForeground(NOTIF_ONLINE, n,
                        temLocalizacao() ? ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION : 0);
            } else {
                startForeground(NOTIF_ONLINE, n);
            }
        } catch (Exception ex) {
            // Sem permissao compativel o Android recusa o servico: nao finge.
            rodando = false;
            stopSelf();
            return START_NOT_STICKY;
        }
        rodando = true;
        if (thread == null) {
            thread = new HandlerThread("vai-e-vem-ofertas");
            thread.start();
            handler = new Handler(thread.getLooper());
            handler.post(buscaOfertas);
        }
        iniciarGps();
        return START_STICKY;
    }

    private final Runnable buscaOfertas = new Runnable() {
        @Override public void run() {
            try { buscarOfertas(); } catch (Exception ignored) { }
            if (rodando && handler != null) handler.postDelayed(this, INTERVALO_BUSCA_MS);
        }
    };

    private void parar() {
        rodando = false;
        if (handler != null) handler.removeCallbacks(buscaOfertas);
        if (locationManager != null && locationListener != null) {
            try { locationManager.removeUpdates(locationListener); } catch (Exception ignored) { }
        }
        if (thread != null) { thread.quitSafely(); thread = null; handler = null; }
        stopForeground(true);
        stopSelf();
    }

    @Override
    public void onDestroy() {
        rodando = false;
        if (handler != null) handler.removeCallbacks(buscaOfertas);
        if (locationManager != null && locationListener != null) {
            try { locationManager.removeUpdates(locationListener); } catch (Exception ignored) { }
        }
        if (thread != null) { thread.quitSafely(); thread = null; }
        super.onDestroy();
    }

    private SharedPreferences prefs() {
        return getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    private boolean temLocalizacao() {
        return checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION)
                == PackageManager.PERMISSION_GRANTED
            || checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
                == PackageManager.PERMISSION_GRANTED;
    }

    private void criarCanais() {
        if (Build.VERSION.SDK_INT < 26) return;
        NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        if (nm == null) return;
        NotificationChannel online = new NotificationChannel(
                CANAL_ONLINE, "Você está online", NotificationManager.IMPORTANCE_LOW);
        online.setDescription("Mostra que o VAI E VEM está buscando solicitações enquanto você está online.");
        nm.createNotificationChannel(online);
        NotificationChannel ofertas = new NotificationChannel(
                CANAL_OFERTAS, "Novas solicitações", NotificationManager.IMPORTANCE_HIGH);
        ofertas.setDescription("Aviso sonoro quando chega corrida ou entrega compatível.");
        Uri som = Uri.parse("android.resource://" + getPackageName() + "/" + R.raw.vai_e_vem_toque);
        ofertas.setSound(som, Notification.AUDIO_ATTRIBUTES_DEFAULT);
        ofertas.enableVibration(true);
        ofertas.setVibrationPattern(new long[]{0, 220, 90, 220});
        nm.createNotificationChannel(ofertas);
    }

    private PendingIntent abrirApp() {
        Intent i = new Intent(this, MainActivity.class);
        i.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        int flags = PendingIntent.FLAG_UPDATE_CURRENT
                | (Build.VERSION.SDK_INT >= 23 ? PendingIntent.FLAG_IMMUTABLE : 0);
        return PendingIntent.getActivity(this, 0, i, flags);
    }

    private Notification notificacaoOnline() {
        Notification.Builder b = Build.VERSION.SDK_INT >= 26
                ? new Notification.Builder(this, CANAL_ONLINE)
                : new Notification.Builder(this);
        Intent pararIntent = new Intent(this, OfertasService.class).setAction(ACTION_STOP);
        int flags = PendingIntent.FLAG_UPDATE_CURRENT
                | (Build.VERSION.SDK_INT >= 23 ? PendingIntent.FLAG_IMMUTABLE : 0);
        PendingIntent parar = PendingIntent.getService(this, 1, pararIntent, flags);
        return b.setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("VAI E VEM — você está online")
                .setContentText("Buscando corridas e entregas compatíveis. Fique offline no app para desligar.")
                .setContentIntent(abrirApp())
                .setOngoing(true)
                .addAction(new Notification.Action.Builder(null, "Parar avisos", parar).build())
                .build();
    }

    static void notificarOferta(Context ctx, String titulo, String texto) {
        NotificationManager nm = (NotificationManager) ctx.getSystemService(NOTIFICATION_SERVICE);
        if (nm == null) return;
        if (Build.VERSION.SDK_INT >= 33
                && ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
                        != PackageManager.PERMISSION_GRANTED) {
            return; // sem permissao: nao finge aviso
        }
        Intent i = new Intent(ctx, MainActivity.class);
        i.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        int flags = PendingIntent.FLAG_UPDATE_CURRENT
                | (Build.VERSION.SDK_INT >= 23 ? PendingIntent.FLAG_IMMUTABLE : 0);
        PendingIntent pi = PendingIntent.getActivity(ctx, 2, i, flags);
        Notification.Builder b = Build.VERSION.SDK_INT >= 26
                ? new Notification.Builder(ctx, CANAL_OFERTAS)
                : new Notification.Builder(ctx);
        Uri som = Uri.parse("android.resource://" + ctx.getPackageName() + "/" + R.raw.vai_e_vem_toque);
        Notification n = b.setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(titulo)
                .setContentText(texto)
                .setStyle(new Notification.BigTextStyle().bigText(texto))
                .setContentIntent(pi)
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_CALL)
                .setPriority(Notification.PRIORITY_HIGH)
                .setSound(som)
                .setVibrate(new long[]{0, 220, 90, 220})
                .build();
        nm.notify(NOTIF_OFERTA, n);
    }

    private void iniciarGps() {
        if (!temLocalizacao() || locationListener != null) return;
        locationManager = (LocationManager) getSystemService(LOCATION_SERVICE);
        if (locationManager == null) return;
        locationListener = new LocationListener() {
            @Override public void onLocationChanged(Location loc) {
                long agora = System.currentTimeMillis();
                if (agora - ultimoEnvioGps < INTERVALO_GPS_MS) return;
                ultimoEnvioGps = agora;
                final Location copia = new Location(loc);
                if (handler != null) handler.post(new Runnable() {
                    @Override public void run() {
                        try { enviarPosicao(copia); } catch (Exception ignored) { }
                    }
                });
            }
            @Override public void onStatusChanged(String p, int s, Bundle e) { }
            @Override public void onProviderEnabled(String p) { }
            @Override public void onProviderDisabled(String p) { }
        };
        try {
            if (locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                locationManager.requestLocationUpdates(
                        LocationManager.GPS_PROVIDER, INTERVALO_GPS_MS, 10f,
                        locationListener, Looper.getMainLooper());
            }
            if (locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                locationManager.requestLocationUpdates(
                        LocationManager.NETWORK_PROVIDER, INTERVALO_GPS_MS, 10f,
                        locationListener, Looper.getMainLooper());
            }
        } catch (Exception ignored) { }
    }

    private void enviarPosicao(Location loc) throws Exception {
        SimpleDateFormat fmt = new SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US);
        fmt.setTimeZone(TimeZone.getTimeZone("UTC"));
        JSONObject corpo = new JSONObject();
        corpo.put("p_lat", loc.getLatitude());
        corpo.put("p_lng", loc.getLongitude());
        corpo.put("p_precisao_m", loc.hasAccuracy() ? Math.round(loc.getAccuracy()) : JSONObject.NULL);
        corpo.put("p_velocidade", loc.hasSpeed() ? loc.getSpeed() : JSONObject.NULL);
        corpo.put("p_rumo", loc.hasBearing() ? loc.getBearing() : JSONObject.NULL);
        corpo.put("p_registrado_em", fmt.format(new Date(loc.getTime())));
        rpc("atualizar_localizacao_profissional", corpo.toString());
    }

    private void buscarOfertas() throws Exception {
        String resposta = rpc("listar_ofertas_profissional", "{}");
        if (resposta == null) return;
        Matcher m = RE_OFERTA_ID.matcher(resposta);
        boolean nova = false;
        while (m.find()) {
            if (ofertasVistas.add(m.group(1))) nova = true;
        }
        // Na primeira busca apos ligar, ofertas ja pendentes tambem avisam:
        // e exatamente o caso de reabrir/ficar online com pedido esperando.
        if (nova) {
            notificarOferta(this, "Nova solicitação VAI E VEM",
                    "Corrida ou entrega compatível esperando. Toque para ver e responder — recusar não gera punição.");
        }
        primeiraBusca = false;
    }

    /** POST RPC no Supabase de teste; renova o token uma vez em 401. */
    private String rpc(String nome, String corpoJson) throws Exception {
        SharedPreferences p = prefs();
        String url = p.getString("url", "");
        String anon = p.getString("anon", "");
        String token = p.getString("token", "");
        if (url.isEmpty() || token.isEmpty()) return null;
        Resultado r = post(url + "/rest/v1/rpc/" + nome, anon, token, corpoJson);
        if (r.codigo == 401) {
            String refresh = p.getString("refresh", "");
            if (!refresh.isEmpty()) {
                JSONObject pedido = new JSONObject();
                pedido.put("refresh_token", refresh);
                Resultado rr = post(url + "/auth/v1/token?grant_type=refresh_token",
                        anon, anon, pedido.toString());
                if (rr.codigo >= 200 && rr.codigo < 300) {
                    JSONObject j = new JSONObject(rr.corpo);
                    String novo = j.optString("access_token", "");
                    if (!novo.isEmpty()) {
                        SharedPreferences.Editor e = p.edit();
                        e.putString("token", novo);
                        String novoRefresh = j.optString("refresh_token", "");
                        if (!novoRefresh.isEmpty()) e.putString("refresh", novoRefresh);
                        e.apply();
                        r = post(url + "/rest/v1/rpc/" + nome, anon, novo, corpoJson);
                    }
                }
            }
        }
        return (r.codigo >= 200 && r.codigo < 300) ? r.corpo : null;
    }

    private static class Resultado {
        final int codigo; final String corpo;
        Resultado(int c, String b) { codigo = c; corpo = b; }
    }

    private Resultado post(String url, String anon, String token, String corpoJson) throws Exception {
        HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
        c.setRequestMethod("POST");
        c.setConnectTimeout(10000);
        c.setReadTimeout(15000);
        c.setRequestProperty("apikey", anon);
        c.setRequestProperty("Authorization", "Bearer " + token);
        c.setRequestProperty("Content-Type", "application/json");
        c.setDoOutput(true);
        byte[] dados = corpoJson.getBytes(StandardCharsets.UTF_8);
        OutputStream out = c.getOutputStream();
        out.write(dados);
        out.close();
        int codigo = c.getResponseCode();
        InputStream in = codigo >= 400 ? c.getErrorStream() : c.getInputStream();
        StringBuilder sb = new StringBuilder();
        if (in != null) {
            BufferedReader br = new BufferedReader(new InputStreamReader(in, StandardCharsets.UTF_8));
            String linha;
            while ((linha = br.readLine()) != null) sb.append(linha);
            br.close();
        }
        c.disconnect();
        return new Resultado(codigo, sb.toString());
    }
}
