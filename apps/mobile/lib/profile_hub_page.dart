import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'profile_page.dart';

const _profileAccent = Color(0xFFD7B7FF);
const _profileViolet = Color(0xFF9B6BFF);

class ProfileHubPage extends StatefulWidget {
  const ProfileHubPage({super.key});

  @override
  State<ProfileHubPage> createState() => _ProfileHubPageState();
}

class _ProfileHubPageState extends State<ProfileHubPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);

  Future<Map<String, dynamic>> _profile() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Sessão não encontrada.');
    }
    return await Supabase.instance.client
        .from('profiles')
        .select('username,display_name,bio,avatar_url,country')
        .eq('id', user.id)
        .single();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FutureBuilder<Map<String, dynamic>>(
          future: _profile(),
          builder: (context, snapshot) {
            final profile = snapshot.data ?? {};
            const fields = [
              'username',
              'display_name',
              'bio',
              'avatar_url',
              'country',
            ];
            final completed = fields
                .where((field) =>
                    profile[field]?.toString().trim().isNotEmpty ?? false)
                .length;
            final percent = (completed * 100 / fields.length).round();

            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Conclusão do perfil',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '$percent%',
                        style: const TextStyle(
                          color: _profileAccent,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: percent / 100,
                      minHeight: 8,
                      backgroundColor: Colors.white12,
                      color: _profileViolet,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Perfil'),
            Tab(text: 'Dinâmica'),
            Tab(text: 'Honra'),
            Tab(text: 'Relacionamento'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: const [
              ProfilePage(),
              _DynamicsTab(),
              _HonorTab(),
              _RelationshipsTab(),
            ],
          ),
        ),
      ],
    );
  }
}

class _DynamicsTab extends StatefulWidget {
  const _DynamicsTab();

  @override
  State<_DynamicsTab> createState() => _DynamicsTabState();
}

class _DynamicsTabState extends State<_DynamicsTab> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Sessão não encontrada.');
    }

    final posts = await client
        .from('posts')
        .select('id,content,media_url,media_type,created_at')
        .eq('author_id', user.id)
        .order('created_at', ascending: false);

    final photos = await client
        .from('profile_photos')
        .select('id,photo_url,caption,created_at')
        .eq('user_id', user.id)
        .order('sort_order', ascending: true)
        .order('created_at', ascending: false);

    final postIds = posts
        .map((post) => post['id'].toString())
        .toList(growable: false);

    final commentCounts = <String, int>{};
    if (postIds.isNotEmpty) {
      final comments = await client
          .from('post_comments')
          .select('post_id')
          .inFilter('post_id', postIds);

      for (final comment in comments) {
        final postId = comment['post_id'].toString();
        commentCounts[postId] = (commentCounts[postId] ?? 0) + 1;
      }
    }

    return {
      'posts': posts.map((item) => Map<String, dynamic>.from(item)).toList(),
      'photos':
          photos.map((item) => Map<String, dynamic>.from(item)).toList(),
      'commentCounts': commentCounts,
    };
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // O FutureBuilder apresenta o erro e permite tentar novamente.
    }
  }

  Widget _postCard(
    Map<String, dynamic> post,
    Map<String, int> commentCounts,
  ) {
    final postId = post['id'].toString();
    final content = post['content']?.toString() ?? '';
    final mediaUrl = post['media_url']?.toString();
    final commentCount = commentCounts[postId] ?? 0;

    return Card(
      color: const Color(0xFF171020),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (content.trim().isNotEmpty)
              Text(content, style: const TextStyle(fontSize: 14)),
            if (mediaUrl != null && mediaUrl.isNotEmpty) ...[
              if (content.trim().isNotEmpty) const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  mediaUrl,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    height: 90,
                    child: Center(
                      child: Icon(Icons.broken_image_outlined),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.mode_comment_outlined,
                  size: 16,
                  color: _profileAccent,
                ),
                const SizedBox(width: 6),
                Text(
                  '$commentCount comentários',
                  style: const TextStyle(color: Colors.white60),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _photoTile(Map<String, dynamic> photo) {
    final url = photo['photo_url']?.toString() ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: url.isEmpty
          ? const ColoredBox(
              color: Color(0xFF2A2035),
              child: Center(child: Icon(Icons.image_not_supported_outlined)),
            )
          : Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const ColoredBox(
                color: Color(0xFF2A2035),
                child: Center(child: Icon(Icons.broken_image_outlined)),
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _tabError(
            'Não foi possível carregar suas publicações e fotos.',
            _refresh,
          );
        }

        final data = snapshot.data ?? {};
        final posts = (data['posts'] as List<Map<String, dynamic>>?) ?? [];
        final photos = (data['photos'] as List<Map<String, dynamic>>?) ?? [];
        final commentCounts =
            (data['commentCounts'] as Map<String, int>?) ?? {};

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              _sectionTitle('Publicações', posts.length),
              if (posts.isEmpty)
                _emptyInfo('Você ainda não publicou nada.')
              else
                ...posts.map((post) => _postCard(post, commentCounts)),
              const SizedBox(height: 8),
              _sectionTitle('Fotos do perfil', photos.length),
              if (photos.isEmpty)
                _emptyInfo('Você ainda não adicionou fotos ao perfil.')
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: photos.length,
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemBuilder: (context, index) => _photoTile(photos[index]),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _HonorTab extends StatefulWidget {
  const _HonorTab();

  @override
  State<_HonorTab> createState() => _HonorTabState();
}

class _HonorTabState extends State<_HonorTab> {
  late Future<Map<String, int>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, int>> _load() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Sessão não encontrada.');
    }

    final posts = await client
        .from('posts')
        .select('id')
        .eq('author_id', user.id);

    final friendshipRows = await client
        .from('friendships')
        .select('friend_id')
        .eq('user_id', user.id);

    final friendIds = friendshipRows
        .map((row) => row['friend_id'].toString())
        .toSet();

    final gifts = await client
        .from('gift_transfers')
        .select('quantity')
        .eq('receiver_id', user.id);

    final receivedGifts = gifts.fold<int>(
      0,
      (total, gift) => total + ((gift['quantity'] as num?)?.toInt() ?? 0),
    );

    return {
      'posts': posts.length,
      'friends': friendIds.length,
      'gifts': receivedGifts,
    };
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // O FutureBuilder apresenta o erro e permite tentar novamente.
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, int>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _tabError(
            'Não foi possível carregar seus indicadores de honra.',
            _refresh,
          );
        }

        final metrics = snapshot.data ?? {};
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Seus indicadores reais',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              _metricCard(
                'Publicações',
                '${metrics['posts'] ?? 0}',
                Icons.article_outlined,
              ),
              const SizedBox(height: 10),
              _metricCard(
                'Amigos',
                '${metrics['friends'] ?? 0}',
                Icons.people_outline,
              ),
              const SizedBox(height: 10),
              _metricCard(
                'Presentes recebidos',
                '${metrics['gifts'] ?? 0}',
                Icons.card_giftcard,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RelationshipsTab extends StatefulWidget {
  const _RelationshipsTab();

  @override
  State<_RelationshipsTab> createState() => _RelationshipsTabState();
}

class _RelationshipsTabState extends State<_RelationshipsTab> {
  late Future<Map<String, List<Map<String, dynamic>>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, List<Map<String, dynamic>>>> _load() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Sessão não encontrada.');
    }
    final userId = user.id;

    final friendsResponse = await client
        .from('friendships')
        .select(
          'friend_id,created_at,'
          'profiles!friendships_friend_id_fkey('
          'username,display_name,avatar_url)',
        )
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    final incomingResponse = await client
        .from('friend_requests')
        .select(
          'sender_id,created_at,'
          'profiles!friend_requests_sender_id_fkey('
          'username,display_name,avatar_url)',
        )
        .eq('receiver_id', userId)
        .eq('status', 'pending')
        .order('created_at', ascending: false);

    final outgoingResponse = await client
        .from('friend_requests')
        .select(
          'receiver_id,created_at,'
          'profiles!friend_requests_receiver_id_fkey('
          'username,display_name,avatar_url)',
        )
        .eq('sender_id', userId)
        .eq('status', 'pending')
        .order('created_at', ascending: false);

    final uniqueFriends = <String, Map<String, dynamic>>{};
    for (final item in friendsResponse) {
      final row = Map<String, dynamic>.from(item);
      final friendId = row['friend_id']?.toString();
      if (friendId != null) {
        uniqueFriends[friendId] = row;
      }
    }

    return {
      'friends': uniqueFriends.values.toList(),
      'incoming': incomingResponse
          .map((item) => Map<String, dynamic>.from(item))
          .toList(),
      'outgoing': outgoingResponse
          .map((item) => Map<String, dynamic>.from(item))
          .toList(),
    };
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // O FutureBuilder apresenta o erro e permite tentar novamente.
    }
  }

  Widget _person(Map<String, dynamic> row) {
    final profile = row['profiles'] as Map<String, dynamic>? ?? {};
    final name =
        (profile['display_name'] ?? profile['username'] ?? 'Usuário')
            .toString();
    final avatar = profile['avatar_url']?.toString();

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      leading: CircleAvatar(
        backgroundColor: const Color(0xFF34204D),
        backgroundImage: avatar != null && avatar.isNotEmpty
            ? NetworkImage(avatar)
            : null,
        child: avatar == null || avatar.isEmpty
            ? const Icon(Icons.person, color: Colors.white70)
            : null,
      ),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: profile['username'] != null
          ? Text('@${profile['username']}')
          : null,
    );
  }

  Widget _group(
    String title,
    List<Map<String, dynamic>> people,
    String emptyMessage,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(title, people.length),
        if (people.isEmpty)
          _emptyInfo(emptyMessage)
        else
          ...people.map(_person),
        const SizedBox(height: 18),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, List<Map<String, dynamic>>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _tabError(
            'Não foi possível carregar seus vínculos sociais.',
            _refresh,
          );
        }

        final data = snapshot.data ?? {};
        final friends = data['friends'] ?? [];
        final incoming = data['incoming'] ?? [];
        final outgoing = data['outgoing'] ?? [];

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              _group(
                'Amigos',
                friends,
                'Você ainda não possui amigos cadastrados.',
              ),
              _group(
                'Solicitações recebidas',
                incoming,
                'Nenhuma solicitação recebida.',
              ),
              _group(
                'Solicitações enviadas',
                outgoing,
                'Nenhuma solicitação enviada.',
              ),
            ],
          ),
        );
      },
    );
  }
}

Widget _sectionTitle(String title, int count) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        Text(
          count.toString(),
          style: const TextStyle(
            color: _profileAccent,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

Widget _emptyInfo(String message) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(message, style: const TextStyle(color: Colors.white60)),
  );
}

Widget _tabError(String message, Future<void> Function() retry) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            color: _profileAccent,
            size: 38,
          ),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: retry,
            child: const Text('Tentar novamente'),
          ),
        ],
      ),
    ),
  );
}

Widget _metricCard(String title, String value, IconData icon) {
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.white10),
    ),
    child: Row(
      children: [
        Icon(icon, color: _profileAccent, size: 28),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(title, style: const TextStyle(color: Colors.white60)),
            ],
          ),
        ),
      ],
    ),
  );
}
