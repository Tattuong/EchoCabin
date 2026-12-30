import 'coin_hud.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'wallet.dart';
import 'play.dart';
import 'shop.dart';
import 'ui.dart';

Future<void> initialize(Wallet w) async {}

class Home extends StatefulWidget {
  final Wallet w;
  final Play p;
  const Home(this.w, this.p, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

const sounds = ['Rain', 'Wind', 'Surf', 'Fire', 'Bells', 'Hum'];
const icons = [
  Icons.grain,
  Icons.air,
  Icons.waves,
  Icons.local_fire_department_outlined,
  Icons.notifications_none,
  Icons.graphic_eq,
];
const scenes = {
  'Hearth': [32, 16, 0, 80, 0, 22],
  'Cove': [0, 25, 90, 0, 34, 0],
  'Rainfall': [82, 40, 5, 0, 0, 0],
  'Dusk': [0, 12, 0, 0, 45, 72],
};
const mixer = MethodChannel('cabin/mixer');
List<double> gains(List<int> values, Set<int> muted, int solo) => [
  for (int i = 0; i < 6; i++)
    (solo >= 0 ? solo == i : !muted.contains(i)) ? values[i] / 100 : 0.0,
];
Future<bool> archive(Wallet w, List<int> values, String name) =>
    w.change((s, l) {
      final id = values.join('-');
      if (l.any((e) => e['id'] == id)) return false;
      l.insert(0, {'id': id, 'name': name, 'levels': values});
      if (s['mix.$id'] != true) {
        s['mix.$id'] = true;
        w.reward(s);
      }
      return true;
    });

class _HomeState extends State<Home> with WidgetsBindingObserver {
  Wallet get w => widget.w;
  late List<int> levels = List<int>.from(
    w.value('levels') ?? scenes.values.first,
  );
  final muted = <int>{};
  int solo = -1;
  bool playing = false;
  Timer? ticker;
  DateTime? end;
  int get remaining => end == null
      ? 0
      : end!.difference(DateTime.now()).inSeconds.clamp(0, 5400);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    mixer.setMethodCallHandler((call) async {
      if (!mounted) return;
      setState(() => playing = false);
      if (call.method == 'failed') toast(context, 'Audio unavailable');
    });
  }

  @override
  void dispose() {
    ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    mixer.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && playing) toggle();
  }

  @override
  void didUpdateWidget(Home old) {
    super.didUpdateWidget(old);
    if (!w.active(Item.toolB) && solo != -1) {
      solo = -1;
      update();
    }
  }

  List<double> get current => gains(levels, muted, solo);
  Future<void> send(String mode) async {
    try {
      await mixer.invokeMethod<void>(mode, {'levels': current});
    } catch (_) {
      if (mounted) {
        setState(() => playing = false);
        toast(context, 'Audio unavailable. Try again.');
      }
    }
  }

  void toggle() {
    if (!playing && current.every((v) => v == 0)) {
      toast(context, 'Turn up a channel first');
      return;
    }
    setState(() => playing = !playing);
    send(playing ? 'play' : 'stop');
  }

  void update() {
    if (playing) send('mix');
  }

  void apply(List v) {
    setState(() {
      levels = List<int>.from(v);
      muted.clear();
      solo = -1;
    });
    update();
    w.save('levels', List.of(levels));
  }

  void timer() => form(
    context,
    'Sleep timer',
    (ctx, set) => Wrap(
      spacing: 8,
      children: [
        for (final n in [5, 15, 30, 45, 60, if (w.active(Item.toolC)) 90, 0])
          ActionChip(
            label: Text(n == 0 ? 'Off' : '$n min'),
            onPressed: () {
              Navigator.pop(ctx);
              ticker?.cancel();
              setState(
                () => end = n == 0
                    ? null
                    : DateTime.now().add(Duration(minutes: n)),
              );
              if (n != 0) {
                ticker = Timer.periodic(const Duration(seconds: 1), (t) {
                  if (remaining <= 0) {
                    if (playing) toggle();
                    end = null;
                    t.cancel();
                  }
                  setState(() {});
                });
              }
            },
          ),
      ],
    ),
  );
  Future<void> save() async {
    final v = current.map((x) => (x * 100).round()).toList();
    if (v.every((x) => x == 0)) {
      toast(context, 'Choose at least one sound');
      return;
    }
    String name = '';
    final ok = await form<bool>(
      context,
      'Save this mix',
      (c, set) => Column(
        children: [
          input('Mix name', name, (v) => name = v),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Save mix'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final created = await archive(
        w,
        v,
        name.trim().isEmpty ? 'Mix ${w.groups.length + 1}' : name.trim(),
      );
      if (mounted) {
        toast(context, created ? 'Mix saved' : 'Already in your library');
      }
    }
  }

  void library() => form(
    context,
    'Your mixes',
    (ctx, set) => w.groups.isEmpty
        ? const Text('Save your first mix with the bookmark.')
        : SizedBox(
            height: 320,
            child: ListView.builder(
              itemCount: w.groups.length,
              itemBuilder: (_, i) {
                final m = w.groups[i];
                return ListTile(
                  leading: const Icon(Icons.multitrack_audio),
                  title: Text(m['name']),
                  subtitle: Text(
                    [
                      for (int j = 0; j < 6; j++)
                        if (m['levels'][j] > 0) sounds[j],
                    ].join(' + '),
                  ),
                  onTap: () {
                    apply(m['levels']);
                    Navigator.pop(ctx);
                  },
                  trailing: IconButton(
                    onPressed: () async {
                      if (await confirm(ctx, 'Delete mix?')) {
                        await w.remove(m['id']);
                        if (ctx.mounted) set(() {});
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                  ),
                );
              },
            ),
          ),
  );
  Color get accent => w.active(Item.first)
      ? const Color(0xff50eae5)
      : w.active(Item.second)
      ? const Color(0xffff8973)
      : w.active(Item.rare)
      ? gold
      : const Color(0xffffd7ab);
  Widget channel(int i, double height) {
    final on = solo >= 0 ? solo == i : !muted.contains(i);
    return Expanded(
      child: Column(
        children: [
          IconButton(
            tooltip: 'Mute ${sounds[i]}',
            onPressed: () {
              setState(() {
                solo = -1;
                if (!muted.add(i)) muted.remove(i);
              });
              update();
            },
            icon: Icon(
              on ? icons[i] : Icons.volume_off,
              color: on ? accent : Colors.white54,
            ),
          ),
          Text(sounds[i], style: txt(13, Colors.white)),
          if (w.active(Item.toolA))
            Text('${levels[i]}%', style: txt(12, accent)),
          SizedBox(
            height: height,
            child: RotatedBox(
              quarterTurns: 3,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 7,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 9,
                  ),
                ),
                child: Slider(
                  key: Key('fader$i'),
                  value: levels[i].toDouble(),
                  max: 100,
                  activeColor: on ? accent : Colors.white38,
                  inactiveColor: Colors.white24,
                  onChanged: (v) {
                    setState(() {
                      levels[i] = v.round();
                      muted.remove(i);
                    });
                    update();
                  },
                  onChangeEnd: (_) => w.save('levels', List.of(levels)),
                ),
              ),
            ),
          ),
          if (w.active(Item.toolB))
            IconButton(
              tooltip: 'Solo ${sounds[i]}',
              onPressed: () {
                setState(() => solo = solo == i ? -1 : i);
                update();
              },
              icon: Icon(
                Icons.headphones,
                color: solo == i ? accent : Colors.white54,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Scaffold(
      backgroundColor: const Color(0xff041822),
      body: Container(
        decoration: BoxDecoration(
          image: DecorationImage(
            alignment: Alignment.topCenter,
            image: const AssetImage('assets/landscape.jpg'),
            fit: BoxFit.cover,
            colorFilter: w.tint == null
                ? null
                : ColorFilter.mode(
                    w.tint!.withValues(alpha: .4),
                    BlendMode.srcATop,
                  ),
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (ctx, b) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: b.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Library',
                          onPressed: library,
                          icon: const Icon(
                            Icons.library_music_outlined,
                            color: Colors.white,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: timer,
                          icon: const Icon(
                            Icons.timer_outlined,
                            color: Colors.white,
                          ),
                          label: Text(
                            end == null
                                ? 'Timer'
                                : '${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, "0")}',
                            style: txt(14, Colors.white),
                          ),
                        ),
                        CoinButton(w, () => openShop(context, w, widget.p)),
                      ],
                    ),
                    SizedBox(
                      height: (height * .24).clamp(68, 220),
                      child: w.active(Item.rare)
                          ? Center(
                              child: Icon(
                                Icons.auto_awesome,
                                size: 42,
                                color: accent,
                              ),
                            )
                          : null,
                    ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Color(0xec051726),
                            Color(0xff051726),
                          ],
                          stops: [0, .2, 1],
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'E C H O   C A B I N',
                            style: txt(
                              14,
                              Colors.white,
                            ).copyWith(letterSpacing: 2),
                          ),
                          Wrap(
                            alignment: WrapAlignment.center,
                            children: [
                              for (final e in scenes.entries)
                                TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                    ),
                                    minimumSize: const Size(40, 46),
                                  ),
                                  onPressed: () => apply(e.value),
                                  child: Text(
                                    e.key,
                                    style: txt(
                                      14,
                                      levels.join() == e.value.join()
                                          ? accent
                                          : Colors.white70,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          Row(
                            children: [
                              for (int i = 0; i < 6; i++)
                                channel(i, (height * .22).clamp(140, 210)),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              IconButton(
                                tooltip: 'Reset',
                                onPressed: () => apply(scenes.values.first),
                                icon: const Icon(
                                  Icons.restart_alt,
                                  color: Colors.white,
                                ),
                              ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Color.lerp(
                                    w.tone,
                                    Colors.white,
                                    .84,
                                  ),
                                  foregroundColor: ink,
                                ),
                                onPressed: toggle,
                                icon: Icon(
                                  playing ? Icons.pause : Icons.play_arrow,
                                ),
                                label: Text(playing ? 'Pause' : 'Play mix'),
                              ),
                              IconButton(
                                tooltip: 'Save',
                                onPressed: save,
                                icon: const Icon(
                                  Icons.bookmark_add_outlined,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'Playback pauses when you leave the app',
                            style: txt(12, Colors.white70, 600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
