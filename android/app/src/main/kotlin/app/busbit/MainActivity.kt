package app.busbit

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Localização pelo LocationManager do próprio Android, sem Google Play Services
 * (o app precisa funcionar em celulares sem Google e ser aceito no F-Droid).
 * Só funciona com o app aberto: nada roda em segundo plano.
 */
class MainActivity : FlutterActivity() {
    private val codigoPermissao = 4711
    private var respostaPermissao: MethodChannel.Result? = null
    private var ouvinteFluxo: LocationListener? = null

    private val gerente: LocationManager
        get() = getSystemService(Context.LOCATION_SERVICE) as LocationManager

    private fun temPermissao(): Boolean =
        checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED ||
            checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED

    private fun provedores(): List<String> =
        listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)
            .filter { runCatching { gerente.isProviderEnabled(it) }.getOrDefault(false) }

    private fun paraMapa(l: Location): Map<String, Any> = mapOf(
        "lat" to l.latitude,
        "lon" to l.longitude,
        "precisao" to l.accuracy.toDouble(),
        "tempo" to l.time,
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val mensageiro = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(mensageiro, "busbit/localizacao").setMethodCallHandler { chamada, resposta ->
            when (chamada.method) {
                "temPermissao" -> resposta.success(temPermissao())
                "pedirPermissao" -> {
                    if (temPermissao()) {
                        resposta.success(true)
                    } else {
                        respostaPermissao = resposta
                        requestPermissions(
                            arrayOf(
                                Manifest.permission.ACCESS_FINE_LOCATION,
                                Manifest.permission.ACCESS_COARSE_LOCATION,
                            ),
                            codigoPermissao,
                        )
                    }
                }
                "posicaoAtual" -> posicaoAtual(resposta)
                else -> resposta.notImplemented()
            }
        }

        EventChannel(mensageiro, "busbit/localizacao/fluxo").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(argumentos: Any?, saida: EventChannel.EventSink) {
                    if (!temPermissao()) {
                        saida.error("sem_permissao", "Sem permissão de localização", null)
                        return
                    }
                    val ouvinte = LocationListener { l -> saida.success(paraMapa(l)) }
                    ouvinteFluxo = ouvinte
                    try {
                        for (p in provedores()) {
                            gerente.requestLocationUpdates(p, 3000L, 5f, ouvinte, Looper.getMainLooper())
                        }
                    } catch (e: SecurityException) {
                        saida.error("sem_permissao", e.message, null)
                    }
                }

                override fun onCancel(argumentos: Any?) {
                    ouvinteFluxo?.let { gerente.removeUpdates(it) }
                    ouvinteFluxo = null
                }
            },
        )
    }

    /** Última posição conhecida se for recente (2 min); senão, espera uma nova (até 15 s). */
    private fun posicaoAtual(resposta: MethodChannel.Result) {
        if (!temPermissao()) {
            resposta.error("sem_permissao", "Sem permissão de localização", null)
            return
        }
        try {
            val recente = provedores()
                .mapNotNull { gerente.getLastKnownLocation(it) }
                .filter { System.currentTimeMillis() - it.time < 120_000 }
                .minByOrNull { it.accuracy }
            if (recente != null) {
                resposta.success(paraMapa(recente))
                return
            }
            val lista = provedores()
            if (lista.isEmpty()) {
                resposta.error("desligada", "Localização desligada no aparelho", null)
                return
            }
            var respondeu = false
            val principal = Handler(Looper.getMainLooper())
            lateinit var ouvinte: LocationListener
            val prazo = Runnable {
                if (!respondeu) {
                    respondeu = true
                    gerente.removeUpdates(ouvinte)
                    resposta.error("tempo", "Não foi possível obter a localização", null)
                }
            }
            ouvinte = LocationListener { l ->
                if (!respondeu) {
                    respondeu = true
                    principal.removeCallbacks(prazo)
                    gerente.removeUpdates(ouvinte)
                    resposta.success(paraMapa(l))
                }
            }
            for (p in lista) {
                gerente.requestLocationUpdates(p, 0L, 0f, ouvinte, Looper.getMainLooper())
            }
            principal.postDelayed(prazo, 15_000)
        } catch (e: SecurityException) {
            resposta.error("sem_permissao", e.message, null)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == codigoPermissao) {
            respostaPermissao?.success(temPermissao())
            respostaPermissao = null
        }
    }

    override fun onDestroy() {
        ouvinteFluxo?.let { gerente.removeUpdates(it) }
        super.onDestroy()
    }
}
