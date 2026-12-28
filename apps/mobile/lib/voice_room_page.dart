// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
  final db = Supabase.instance.client;
  Room? room;
  EventsListener<RoomEvent>? listener;
  bool connecting = true;
  bool connected = false;
  bool microphoneMuted = true;
  bool speakerEnabled = true;
  bool leaving = false;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    connect();
  }

  Future<void> connect() async {
    Room? pendingRoom;
    try {
      final response = await db.functions.invoke(
        'livekit-token',
        body: {'room_id': widget.roomId},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final serverUrl = data['server_url']?.toString() ?? '';
      final token = data['participant_token']?.toString() ?? '';
      if (serverUrl.isEmpty || token.isEmpty) {
        throw Exception('O servidor não retornou os dados da conexão de voz.');
      }

      final activeRoom = Room(
        roomOptions: RoomOptions(adaptiveStream: true, dynacast: true),
      );
      room = activeRoom;
      pendingRoom = activeRoom;
      activeRoom.addListener(onRoomChanged);
      listener = activeRoom.createListener()
        ..on<ParticipantConnectedEvent>((_) => onRoomChanged())
        ..on<ParticipantDisconnectedEvent>((_) => onRoomChanged())
        ..on<RoomDisconnectedEvent>((_) {
          if (mounted) setState(() => connected = false);
        });

      await activeRoom.connect(serverUrl, token);
      await activeRoom.localParticipant!.setMicrophoneEnabled(false);
      await AudioManager.instance.setSpeakerOutputPreferred(true);

      if (mounted) {
        setState(() {
          connecting = false;
          connected = true;
          microphoneMuted = true;
          speakerEnabled = true;
          errorMessage = null;
        });
      }
    } catch (e) {
      listener?.dispose();
      listener = null;
      pendingRoom?.removeListener(onRoomChanged);
      try {
        await pendingRoom?.disconnect();
      } catch (_) {}
      if (identical(room, pendingRoom)) room = null;
      if (mounted) {
        setState(() {
          connecting = false;
          connected = false;
          errorMessage = e.toString();
        });
      }
    }
  }

  void onRoomChanged() {
    if (mounted) setState(() {});
  }

  Future<void> toggleMicrophone() async {
    final activeRoom = room;
    if (activeRoom == null || !connected) return;
    try {
      final enable = microphoneMuted;
      await activeRoom.localParticipant!.setMicrophoneEnabled(enable);
      if (mounted) setState(() => microphoneMuted = !enable);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível alterar o microfone: $e')),
        );
      }
    }
  }

  Future<void> toggleSpeaker() async {
    final enable = !speakerEnabled;
    try {
      await AudioManager.instance.setSpeakerOutputPreferred(enable);
      if (mounted) setState(() => speakerEnabled = enable);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível alterar o áudio: $e')),
        );
      }
    }
  }

  Future<void> leaveMembership() async {
    try {
      await db.rpc('leave_voice_room', params: {'p_room_id': widget.roomId});
    } catch (_) {}
  }

  Future<void> leave() async {
    if (leaving) return;
    leaving = true;
    try {
      await room?.disconnect();
    } catch (_) {}
    await leaveMembership();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    listener?.dispose();
    room?.removeListener(onRoomChanged);
    final activeRoom = room;
    if (activeRoom != null) unawaited(activeRoom.disconnect());
    if (!leaving) unawaited(leaveMembership());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final participants = room?.remoteParticipants.values.toList() ?? [];
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.roomName),
        actions: [
          IconButton(
            tooltip: 'Atualizar participantes',
            onPressed: onRoomChanged,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 24),
            const Icon(Icons.graphic_eq, size: 58, color: Color(0xFFB78BFF)),
            const SizedBox(height: 10),
            Text(
              connecting
                  ? 'Conectando à sala...'
                  : connected
                      ? 'Você está na sala de voz'
                      : 'Não foi possível conectar',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text('${participants.length + (connected ? 1 : 0)} participante(s)'),
            if (connecting) const Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
            if (errorMessage != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.orangeAccent),
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (connected)
                    const ListTile(
                      leading: CircleAvatar(child: Icon(Icons.person)),
                      title: Text('Você'),
                      subtitle: Text('Conectado'),
                      trailing: Icon(Icons.mic_off),
                    ),
                  for (final participant in participants)
                    ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                      title: Text(
                        'Participante ${participant.identity.replaceFirst('u_', '').substring(0, 8)}',
                      ),
                      subtitle: const Text('Conectado à sala'),
                      trailing: const Icon(Icons.graphic_eq),
                    ),
                ],
              ),
            ),
            if (connected)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: toggleMicrophone,
                      icon: Icon(microphoneMuted ? Icons.mic_off : Icons.mic),
                      label: Text(microphoneMuted ? 'Ativar microfone' : 'Silenciar'),
                    ),
                    IconButton.filledTonal(
                      tooltip: speakerEnabled ? 'Desativar alto-falante' : 'Ativar alto-falante',
                      onPressed: toggleSpeaker,
                      icon: Icon(speakerEnabled ? Icons.volume_up : Icons.hearing_disabled),
                    ),
                    IconButton.filled(
                      tooltip: 'Sair da sala',
                      style: IconButton.styleFrom(backgroundColor: Colors.redAccent),
                      onPressed: leave,
                      icon: const Icon(Icons.call_end),
                    ),
                  ],
                ),
              ),
            if (!connected && !connecting)
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: () {
                    setState(() {
                      connecting = true;
                      errorMessage = null;
                    });
                    connect();
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Tentar novamente'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
