package com.EchoCabinMNG.EchoCabin

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.media.AudioManager
import android.os.Process
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread
import kotlin.math.*
import java.util.Random

class MainActivity:FlutterActivity(){
    @Volatile private var token=0
    @Volatile private var levels=DoubleArray(6)
    private lateinit var channel:MethodChannel
    private val audio by lazy {getSystemService(AUDIO_SERVICE) as AudioManager}
    private val focus=AudioManager.OnAudioFocusChangeListener{ state ->
        if(state<0) runOnUiThread{ stop();channel.invokeMethod("paused",null) }
    }
    override fun configureFlutterEngine(engine:FlutterEngine) {
        super.configureFlutterEngine(engine)
        channel=MethodChannel(engine.dartExecutor.binaryMessenger,"cabin/mixer")
        channel.setMethodCallHandler {call,reply->
            when(call.method){
                "stop"->{stop();reply.success(null)}
                "play","mix"->{
                    levels=call.argument<List<Double>>("levels")!!.toDoubleArray()
                    if(call.method=="play"){
                        if(audio.requestAudioFocus(focus,AudioManager.STREAM_MUSIC,AudioManager.AUDIOFOCUS_GAIN)!=AudioManager.AUDIOFOCUS_REQUEST_GRANTED){
                            reply.error("focus","Audio busy",null)
                            return@setMethodCallHandler
                        }
                        val id=++token
                        thread(name="CabinDSP"){ render(id) }
                    }
                    reply.success(null)
                }
                else->reply.notImplemented()
            }
        }
    }
    private fun stop(){token++;audio.abandonAudioFocus(focus)}
    override fun onStop(){stop();super.onStop()}
    private fun render(id:Int){
        var output:AudioTrack?=null
        try {
            Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
            val rate=24000
            val mask=AudioFormat.CHANNEL_OUT_MONO
            val fmt=AudioFormat.ENCODING_PCM_16BIT
            val player=AudioTrack.Builder().setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
                .setAudioFormat(AudioFormat.Builder().setEncoding(fmt).setSampleRate(rate).setChannelMask(mask).build())
                .setBufferSizeInBytes(max(4800,AudioTrack.getMinBufferSize(rate,mask,fmt))).build()
            output=player
            player.play()
            val rng=Random()
            var wind=0.0
            var surf=0.0
            var embers=0.0
            var crack=0.0
            var bell=0.0
            var note=440.0
            val chord=doubleArrayOf(329.63,440.0,493.88,659.25,739.99)
            var t=0.0
            val gain=DoubleArray(6)
            val samples=ShortArray(480)
            while(token==id){
                val target=levels
                for(i in samples.indices){
                    for(k in gain.indices)gain[k]+=(target[k]-gain[k])*.0015
                    val noise=rng.nextDouble()*2-1
                    val pink=rng.nextDouble()*2-1
                    wind+=.018*(pink-wind)
                    surf+=.14*(noise-surf)
                    embers+=.06*(pink-embers)
                    if(rng.nextInt(4100)==1)crack=rng.nextDouble()
                    if(rng.nextInt(92000)==1 && bell<.18){bell=.65;note=chord[rng.nextInt(5)]}
                    val phase=2*PI*t
                    val rain=(noise*.26+surf*.56)*(.84+.12*sin(.63*t))
                    val breeze=wind*(1.8+.8*sin(.51*t)+.3*sin(1.2*t))
                    val tide=surf*(.62+.38*sin(.81*t+.35*sin(.22*t)))
                    val fire=embers*.65+pink*crack*.65
                    val chime=bell*(sin(note*phase)+.33*sin(phase*note*2.005))*.32
                    val pad=(sin(110*phase)+sin(164.81*phase)+sin(220.3*phase))*(.07+.025*sin(.35*t))
                    val mixed=rain*gain[0]+breeze*gain[1]+tide*gain[2]+fire*gain[3]+chime*gain[4]+pad*gain[5]
                    samples[i]=(tanh(mixed)*22500).toInt().toShort()
                    crack*=.997
                    bell*=.99996
                    t+=1.0/rate
                }
                check(player.write(samples,0,samples.size)>0)
            }
        }catch(_:Exception){
            runOnUiThread{if(token==id){stop();channel.invokeMethod("failed",null)}}
        }finally{output?.release()}
    }
}
