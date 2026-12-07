import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import 'widgets/game_widgets.dart';

/// Chat de un canal. Solo se observó el canal 'goblin' (privado de los goblins).
class ChatPanel extends StatefulWidget {
  const ChatPanel({super.key, required this.c, required this.channel, required this.title});
  final GameController c;
  final String channel, title;

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    _text.clear();
    await runAction(context, () => widget.c.sendChat(t, channel: widget.channel));
  }

  @override
  Widget build(BuildContext context) {
    final msgs = widget.c.chat.where((m) => m.channel == widget.channel).toList();
    final shown = msgs.length > 30 ? msgs.sublist(msgs.length - 30) : msgs;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          if (shown.isEmpty) const Text('Sin mensajes todavía.'),
          for (final m in shown)
            Text.rich(TextSpan(children: [
              TextSpan(
                text: '${m.fromUsername}: ',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: m.fromId == widget.c.myId ? Colors.greenAccent : null,
                ),
              ),
              TextSpan(text: m.text),
            ])),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _text,
                decoration: const InputDecoration(hintText: 'Mensaje', isDense: true),
                onSubmitted: (_) => _send(),
              ),
            ),
            IconButton(onPressed: _send, icon: const Icon(Icons.send)),
          ]),
        ]),
      ),
    );
  }
}
