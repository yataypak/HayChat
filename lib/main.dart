import 'package:flutter/material.dart';

void main() => runApp(const HayChatApp());

class HayChatApp extends StatelessWidget {
  const HayChatApp({super.key});

  @override
  Widget build(BuildContext context) {
    const emerald = Color(0xFF087F67);
    return MaterialApp(
      title: 'HayChat',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: emerald),
        scaffoldBackgroundColor: const Color(0xFFF7F9F8),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: emerald,
          brightness: Brightness.dark,
        ),
      ),
      home: const HayChatHome(),
    );
  }
}

class HayChatHome extends StatefulWidget {
  const HayChatHome({super.key});

  @override
  State<HayChatHome> createState() => _HayChatHomeState();
}

class _HayChatHomeState extends State<HayChatHome> {
  int tab = 0;

  static const chats = [
    ('HayChat Ekibi', 'Yeni özellikler yakında burada!', '09:42', 'H', 3),
    ('Ayşe', 'Fotoğrafları gönderdim 🙂', '08:56', 'A', 0),
    ('Mehmet', 'Tamamdır, görüşürüz.', 'Dün', 'M', 0),
    ('Yazılım Topluluğu', 'Ali: Harika olmuş 🚀', 'Dün', 'Y', 12),
    ('Aile', 'Akşam kaçta geliyorsun?', 'Pzt', 'A', 1),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      _chatPage(context),
      const _Placeholder(icon: Icons.groups_2_outlined, title: 'Topluluklar', text: 'Toplulukların burada görünecek.'),
      const _Placeholder(icon: Icons.explore_outlined, title: 'Keşfet', text: 'Kanalları ve yeni içerikleri keşfet.'),
      const _Placeholder(icon: Icons.settings_outlined, title: 'Ayarlar', text: 'Profil, gizlilik ve uygulama tercihleri.'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('HayChat', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        actions: [
          IconButton(onPressed: () {}, icon: const Icon(Icons.search_rounded)),
          IconButton(onPressed: () {}, icon: const Icon(Icons.more_vert_rounded)),
        ],
      ),
      body: IndexedStack(index: tab, children: pages),
      floatingActionButton: tab == 0
          ? FloatingActionButton(
              onPressed: () {},
              backgroundColor: const Color(0xFF087F67),
              foregroundColor: Colors.white,
              child: const Icon(Icons.chat_rounded),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Sohbetler'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Topluluk'),
          NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Keşfet'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Ayarlar'),
        ],
      ),
    );
  }

  Widget _chatPage(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Sohbetlerde ara',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
            ),
          ),
        ),
        SizedBox(
          height: 98,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: const [
              _Status(label: 'Durumum', icon: Icons.add),
              _Status(label: 'Ayşe'),
              _Status(label: 'Mehmet'),
              _Status(label: 'Zeynep'),
              _Status(label: 'Can'),
              _Status(label: 'Elif'),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Son mesajlar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: chats.length,
            separatorBuilder: (_, __) => const Divider(height: 1, indent: 82),
            itemBuilder: (context, index) {
              final chat = chats[index];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                leading: CircleAvatar(
                  radius: 26,
                  backgroundColor: const Color(0xFFE0F1EC),
                  child: Text(chat.$4, style: const TextStyle(color: Color(0xFF087F67), fontWeight: FontWeight.bold)),
                ),
                title: Text(chat.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(chat.$2, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(chat.$3, style: Theme.of(context).textTheme.labelSmall),
                    const SizedBox(height: 6),
                    if (chat.$5 > 0)
                      CircleAvatar(
                        radius: 10,
                        backgroundColor: const Color(0xFF087F67),
                        child: Text('${chat.$5}', style: const TextStyle(color: Colors.white, fontSize: 10)),
                      ),
                  ],
                ),
                onTap: () {},
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.label, this.icon = Icons.person_outline});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 74,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF18A582), width: 2)),
              child: CircleAvatar(
                radius: 25,
                backgroundColor: const Color(0xFFE4F1EC),
                child: Icon(icon, color: const Color(0xFF087F67)),
              ),
            ),
            const SizedBox(height: 5),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 62, color: const Color(0xFF087F67)),
              const SizedBox(height: 16),
              Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(text, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
