// Data classes for API responses.

int asInt(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? 0}') ?? 0);
double asDouble(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? 0}') ?? 0;
List<String> asStrings(dynamic v) => v is List ? v.map((e) => e.toString()).toList() : <String>[];
DateTime? asDate(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
Map<String, dynamic> asMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> asMapList(dynamic v) => v is List ? v.map((e) => asMap(e)).toList() : <Map<String, dynamic>>[];

class AppConfig {
  final String appName;
  final String tagline;
  final String splashQuote;
  final String onboardTitle;
  final String onboardText;
  final String onboardImage;
  final String logo;
  final String currency;
  final String supportPhone;
  final bool freeMode;
  final String agoraAppId;
  final bool upiEnabled;
  final List<int> donationAmounts;
  final String donationNote;
  final List<String> skills;
  final List<String> languages;
  final List<Map<String, dynamic>> signs;
  final int chatPollMs;
  final int astroPollMs;
  final int callPollMs;
  final int livePollMs;

  /// Login options set in Admin → App Settings → Login methods.
  final Map<String, dynamic> login;

  /// App appearance from Admin → App Settings → App appearance (colours, fonts, text size).
  final Map<String, dynamic> theme;

  /// Firebase client settings for push (Admin → Notifications → Settings).
  final Map<String, dynamic> push;

  /// Community & Safety: {user_posts, post_approval, gifts, reactions}.
  final Map<String, dynamic> community;

  /// Admin → App Content: home screen sections in order [{key, title, visible}], consultation categories, legal pages.
  final List<Map<String, dynamic>> homeSections;
  final List<Map<String, dynamic>> consultCategories;
  final List<Map<String, dynamic>> legalPages;

  /// Sections to show on the home screen, in the admin's order (all of them when the server sent none).
  List<Map<String, dynamic>> visibleSections(List<String> known) {
    if (homeSections.isEmpty) {
      return [
        for (final k in known) {'key': k, 'title': ''}
      ];
    }
    return homeSections.where((s) => s['visible'] != false && known.contains(s['key'])).toList();
  }

  /// Admin → App Content → Features & menu: {feature: {home, menu, profile}}; false = hidden there.
  final Map<String, dynamic> features;

  /// Side menu: {style: 'full'|'short', short: [menu keys]}.
  final Map<String, dynamic> menu;

  /// Features of the home "Divine Services" section: hiding that section on Home hides them in the menu and Profile too.
  static const divineFeatures = {'temples', 'epooja', 'live', 'donation', 'mantra', 'community'};

  bool sectionHidden(String key) => homeSections.any((s) => s['key'] == key && s['visible'] == false);

  /// Whether [feature] is shown at [place] ('home', 'menu', 'profile'). Shown unless the admin turned it off.
  bool shows(String feature, String place) {
    if (divineFeatures.contains(feature) && sectionHidden('services_grid')) return false;
    return asMap(features[feature])[place] != false;
  }

  bool get shortMenu => menu['style'] == 'short';

  /// Whether side-menu entry [key] is shown (short menu keeps only the admin's chosen entries).
  bool menuShows(String key) => !shortMenu || asStrings(menu['short']).contains(key);

  String sectionTitle(String key, String fallback) {
    for (final s in homeSections) {
      if (s['key'] == key && (s['title'] ?? '').toString().isNotEmpty) return s['title'].toString();
    }
    return fallback;
  }

  bool get userPosts => community['user_posts'] != false;
  bool get giftsEnabled => community['gifts'] != false;
  bool get premiumEnabled => community['premium'] != false;
  List<String> get reactions {
    final r = asStrings(community['reactions']);
    return r.isEmpty ? const ['❤️', '🙏', '🔥', '👏', '🌸', '🕉️'] : r;
  }

  AppConfig({
    this.appName = 'DharmSetu',
    this.tagline = 'Bhakti • Seva • Samvaad',
    this.splashQuote = '',
    this.onboardTitle = '',
    this.onboardText = '',
    this.onboardImage = '',
    this.logo = '',
    this.currency = '₹',
    this.supportPhone = '',
    this.freeMode = true,
    this.agoraAppId = '',
    this.upiEnabled = false,
    this.donationAmounts = const [101, 501, 1001, 5001],
    this.donationNote = '',
    this.skills = const [],
    this.languages = const [],
    this.signs = const [],
    this.chatPollMs = 1500,
    this.astroPollMs = 3000,
    this.callPollMs = 2000,
    this.livePollMs = 2500,
    this.login = const {},
    this.theme = const {},
    this.push = const {},
    this.community = const {},
    this.homeSections = const [],
    this.consultCategories = const [],
    this.legalPages = const [],
    this.features = const {},
    this.menu = const {},
  });

  /// Whether [method] ('mobile', 'email', 'google') is turned on for the app of [role] ('user' / 'astrologer').
  /// Without config from the server, mobile and email are shown and Google is hidden.
  bool loginEnabled(String role, String method) {
    final r = asMap(login[role]);
    return r.isEmpty ? method != 'google' : r[method] == true;
  }

  String get googleClientId => login['google_client_id']?.toString() ?? '';

  /// 'sms', 'whatsapp' or 'whatsapp_sms'.
  String get otpChannel => login['otp_channel']?.toString() ?? 'sms';

  factory AppConfig.fromJson(Map<String, dynamic> j) {
    final poll = asMap(j['poll']);
    return AppConfig(
      appName: j['app_name'] ?? 'DharmSetu',
      tagline: j['tagline'] ?? '',
      splashQuote: j['splash_quote'] ?? '',
      onboardTitle: j['onboard_title'] ?? '',
      onboardText: j['onboard_text'] ?? '',
      onboardImage: j['onboard_image'] ?? '',
      logo: j['logo'] ?? '',
      currency: j['currency_symbol'] ?? '₹',
      supportPhone: j['support_phone'] ?? '',
      freeMode: j['free_mode'] != false,
      agoraAppId: j['agora_app_id'] ?? '',
      upiEnabled: j['upi_enabled'] == true,
      donationAmounts: (j['donation_amounts'] as List? ?? [101, 501, 1001, 5001]).map(asInt).toList(),
      donationNote: j['donation_note'] ?? '',
      skills: asStrings(j['skills']),
      languages: asStrings(j['languages']),
      signs: asMapList(j['signs']),
      chatPollMs: asInt(poll['chat_ms'] ?? 1500),
      astroPollMs: asInt(poll['astro_ms'] ?? 3000),
      callPollMs: asInt(poll['call_ms'] ?? 2000),
      livePollMs: asInt(poll['live_ms'] ?? 2500),
      login: asMap(j['login']),
      theme: asMap(j['theme']),
      push: asMap(j['push']),
      community: asMap(j['community']),
      homeSections: asMapList(asMap(j['community'])['home_sections'] ?? j['home_sections']),
      consultCategories: asMapList(asMap(j['community'])['consult_categories'] ?? j['consult_categories']),
      legalPages: asMapList(asMap(j['community'])['legal_pages'] ?? j['legal_pages']),
      features: asMap(asMap(j['community'])['features'] ?? j['features']),
      menu: asMap(asMap(j['community'])['menu'] ?? j['menu']),
    );
  }
}

class Astrologer {
  final int id;
  final String name;
  final String designation;
  final String? photo;
  final String? coverImage;
  final int experienceYears;
  final List<String> languages;
  final List<String> skills;
  final String? shortBio;
  final String? bio;
  final double chatRate;
  final double callRate;
  final bool isFree;
  final double rating;
  final int ratingCount;
  final int totalConsultations;
  final int followersCount;
  final bool chatEnabled;
  final bool callEnabled;
  final bool online;
  final bool busy;
  final bool verified; // blue tick, turned on per astrologer by admin
  final Map<String, dynamic> raw;

  Astrologer({
    required this.id,
    required this.name,
    this.designation = 'Pandit',
    this.photo,
    this.coverImage,
    this.experienceYears = 0,
    this.languages = const [],
    this.skills = const [],
    this.shortBio,
    this.bio,
    this.chatRate = 0,
    this.callRate = 0,
    this.isFree = true,
    this.rating = 0,
    this.ratingCount = 0,
    this.totalConsultations = 0,
    this.followersCount = 0,
    this.chatEnabled = true,
    this.callEnabled = true,
    this.online = false,
    this.busy = false,
    this.verified = false,
    this.raw = const {},
  });

  factory Astrologer.fromJson(Map<String, dynamic> j) => Astrologer(
        id: asInt(j['id']),
        name: j['name'] ?? '',
        designation: j['designation'] ?? 'Pandit',
        photo: j['photo'],
        coverImage: j['cover_image'],
        experienceYears: asInt(j['experience_years']),
        languages: asStrings(j['languages']),
        skills: asStrings(j['skills']),
        shortBio: j['short_bio'],
        bio: j['bio'],
        chatRate: asDouble(j['chat_rate']),
        callRate: asDouble(j['call_rate']),
        isFree: j['is_free'] != false,
        rating: asDouble(j['rating']),
        ratingCount: asInt(j['rating_count']),
        totalConsultations: asInt(j['total_consultations']),
        followersCount: asInt(j['followers_count']),
        chatEnabled: j['chat_enabled'] != false,
        callEnabled: j['call_enabled'] != false,
        online: j['online'] == true,
        busy: j['busy'] == true,
        verified: j['verified'] == true,
        raw: j,
      );
}

class ChatMessage {
  final int id;
  final String sender; // user | astrologer | system
  final String body;
  final DateTime createdAt;
  final bool pending;

  ChatMessage({required this.id, required this.sender, required this.body, required this.createdAt, this.pending = false});

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: asInt(j['id']),
        sender: j['sender'] ?? 'system',
        body: j['body'] ?? '',
        createdAt: asDate(j['created_at']) ?? DateTime.now(),
      );
}

class Conversation {
  final int id;
  final Map<String, dynamic> peer;
  final String? lastMessage;
  final String? lastSender;
  final DateTime? lastAt;
  final int unread;
  final bool hasActiveChat;

  Conversation({
    required this.id,
    required this.peer,
    this.lastMessage,
    this.lastSender,
    this.lastAt,
    this.unread = 0,
    this.hasActiveChat = false,
  });

  String get peerName => peer['name']?.toString() ?? '';
  String? get peerPhoto => peer['photo']?.toString();
  bool get peerOnline => peer['online'] == true;

  factory Conversation.fromJson(Map<String, dynamic> j) {
    final last = asMap(j['last_message']);
    return Conversation(
      id: asInt(j['id']),
      peer: asMap(j['peer']),
      lastMessage: last['body'],
      lastSender: last['sender'],
      lastAt: asDate(last['created_at']),
      unread: asInt(j['unread']),
      hasActiveChat: j['has_active_chat'] == true,
    );
  }
}

class Consultation {
  final int id;
  final String type; // chat | video
  final String status;
  final int durationSeconds;
  final DateTime? createdAt;
  final int? rating;
  final int? conversationId;
  final Map<String, dynamic> peer;

  Consultation({
    required this.id,
    required this.type,
    required this.status,
    this.durationSeconds = 0,
    this.createdAt,
    this.rating,
    this.conversationId,
    this.peer = const {},
  });

  factory Consultation.fromJson(Map<String, dynamic> j) => Consultation(
        id: asInt(j['id']),
        type: j['type'] ?? 'chat',
        status: j['status'] ?? '',
        durationSeconds: asInt(j['duration_seconds']),
        createdAt: asDate(j['created_at']),
        rating: j['rating'] == null ? null : asInt(j['rating']),
        conversationId: j['conversation_id'] == null ? null : asInt(j['conversation_id']),
        peer: asMap(j['peer']),
      );
}

class LiveComment {
  final int id;
  final String name;
  final String body;
  final String kind; // comment | donation | gift | reaction | join
  final bool isHost;
  final double? amount;
  final bool mine;
  final bool fromUser;
  final Map<String, dynamic> gift; // icon, image, animation, name (kind == gift)

  LiveComment({
    required this.id,
    required this.name,
    required this.body,
    this.kind = 'comment',
    this.isHost = false,
    this.amount,
    this.mine = false,
    this.fromUser = false,
    this.gift = const {},
  });

  factory LiveComment.fromJson(Map<String, dynamic> j) => LiveComment(
        id: asInt(j['id']),
        name: j['name'] ?? '',
        body: j['body'] ?? '',
        kind: j['kind'] ?? 'comment',
        isHost: j['is_host'] == true,
        amount: j['amount'] == null ? null : asDouble(j['amount']),
        mine: j['mine'] == true,
        fromUser: j['from_user'] == true,
        gift: asMap(j['gift']),
      );
}

String formatDuration(int seconds) {
  if (seconds < 60) return '$seconds sec';
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return s == 0 ? '$m min' : '$m min $s sec';
}

String formatMoney(num value, [String currency = '₹']) {
  final v = value.round();
  final s = v.toString();
  if (s.length <= 3) return '$currency$s';
  // Indian grouping: 1,23,456
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '$currency${parts.join(',')},$last3';
}

String compactCount(int n) {
  if (n >= 10000000) return '${(n / 10000000).toStringAsFixed(1)}Cr';
  if (n >= 100000) return '${(n / 100000).toStringAsFixed(1)}L';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
  return '$n';
}

/// Short text for a chat message in lists and transcripts ("📷 Photo", "🎬 Video", "🎁 Diya").
String messagePreview(String? body) {
  final b = body ?? '';
  if (b.startsWith('[image]')) return '📷 Photo';
  if (b.startsWith('[video]')) return '🎬 Video';
  if (b.startsWith('[gift]')) {
    final m = RegExp(r'"icon":"([^"]*)".*?"name":"([^"]*)"|"name":"([^"]*)".*?"icon":"([^"]*)"').firstMatch(b);
    if (m != null) return '🎁 ${m.group(1) ?? m.group(4) ?? ''} ${m.group(2) ?? m.group(3) ?? ''}'.trim();
    return '🎁 Gift';
  }
  return b;
}
