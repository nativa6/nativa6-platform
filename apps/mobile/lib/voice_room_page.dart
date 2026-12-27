import 'dart:async';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' hide ConnectionState;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Live multi-user voice room powered by LiveKit.
/// The access token is always issued by the authenticated Supabase Edge Function.
class VoiceRoomPage extends StatefulWidget {
  const VoiceRoomPage({
    super.key,
    required this.roomId,
    required this.roomName,
  });

  final String roomId;
  final String roomName;

  @override
  State<VoiceRoomPage> createState() => _VoiceRoomPageState();
}

class _VoiceRoomPageState extends State<VoiceRoomPage> {
  Room? _room;
  bool _connecting = false;
  bool _connected = false;
  bool _muted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _connect() async {
    if (_connecting || _connected) return;
    setState(() {
      _connecting = true;
      _error = null;
    });

    Room? room;
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'livekit-token',
        body: {'room_id': widget.roomId},
      );
      if (response.status < 200 || response.status >= 300) {
        throw Exception('Não foi possível obter acesso à sala de voz.');
      }
      final payload = Map<String, dynamic>.from(response.data as Map);
      final serverUrl = payload['server_url']?.toString();
      final participantToken = payload['participant_token']?.toString();
      if (serverUrl == null ||
          serverUrl.isEmpty ||
          participantToken == null ||
          participantToken.isEmpty) {
        throw Exception('O servidor não retornou os dados de conexão.');
      }

      room = Room(roomOptions: RoomOptions(adaptiveStream: true, dynacast: true));
      await room.connect(serverUrl, participantToken);
      final localParticipant = room.localParticipant;
      if (localParticipant == null) {
        throw StateError('O participante local não foi inicializado após a conexão.');
      }
      await localParticipant.setMicrophoneEnabled(true);

      if (!mounted) {
        await room.disconnect();
        return;
      }
      setState(() {
        _room = room;
        _connected = true;
        _muted = false;
      });
    } catch (error) {
      if (room != null) {
        await room.disconnect();
      }
      if (mounted) {
        setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _toggleMicrophone() async {
    final room = _room;
    if (room == null || !_connected) return;
    try {
      final localParticipant = room.localParticipant;
      if (localParticipant == null) {
        throw StateError('O participante local não está disponível.');
      }
      final enable = _muted;
      await localParticipant.setMicrophoneEnabled(enable);
      if (mounted) setState(() => _muted = !enable);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível alterar o microfone: $error')),
        );
      }
    }
  }

  Future<void> _leave() async {
    final room = _room;
    _room = null;
    if (room != null) await room.disconnect();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    final room = _room;
    if (room != null) unawaited(room.disconnect());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.roomName)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.graphic_eq, size: 76, color: Color(0xFF9B6BFF)),
              const SizedBox(height: 20),
              Text(
                widget.roomName,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              if (_connecting) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 12),
                const Text('Conectando à sala de voz...'),
              ] else if (_connected) ...[
                const Icon(Icons.check_circle, color: Colors.green, size: 28),
                const SizedBox(height: 8),
                const Text('Você está conectado à conversa por voz.'),
                const SizedBox(height: 28),
                FilledButton.icon(
                  onPressed: _toggleMicrophone,
                  icon: Icon(_muted ? Icons.mic_off : Icons.mic),
                  label: Text(_muted ? 'Ativar microfone' : 'Silenciar microfone'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _leave,
                  icon: const Icon(Icons.call_end),
                  label: const Text('Sair da sala de voz'),
                ),
              ] else ...[
                const Icon(Icons.error_outline, color: Colors.orange, size: 30),
                const SizedBox(height: 10),
                Text(
                  _error ?? 'Não foi possível conectar à sala.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _connect,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Tentar novamente'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Voltar ao chat'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
