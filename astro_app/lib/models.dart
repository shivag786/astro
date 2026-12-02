// Plain data classes for API responses.

int _int(dynamic v) => v is int ? v : int.tryParse('${v ?? 0}') ?? 0;
double _double(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? 0}') ?? 0;
List<String> _strings(dynamic v) => v is List ? v.map((e) => e.toString()).toList() : <String>[];
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

class AppConfig {
  final String appName;
  final String currency;
  final bool freeMode;
  final int freeTrialMinutes;
  final String supportPhone;
  final String agoraAppId;
  final List<String> skills;
  final List<String> languages;
  final int chatPollMs;
  final int astroPollMs;
  final int callPollMs;

  AppConfig({
    this.appName = 'Astro Connect',
    this.currency = '₹',
    this.freeMode = true,
    this.freeTrialMinutes = 0,
    this.supportPhone = '',
    this.agoraAppId = '',
    this.skills = const [],
    this.languages = const [],
    this.chatPollMs = 1500,
    this.astroPollMs = 3000,
    this.callPollMs = 2000,
  });

  factory AppConfig.fromJson(Map<String, dynamic> j) {
    final poll = (j['poll'] as Map?) ?? {};
    return AppConfig(
      appName: j['app_name'] ?? 'Astro Connect',
      currency: j['currency_symbol'] ?? '₹',
      freeMode: j['free_mode'] == true,
      freeTrialMinutes: _int(j['free_trial_minutes']),
      supportPhone: j['support_phone'] ?? '',
      agoraAppId: j['agora_app_id'] ?? '',
      skills: _strings(j['skills']),
      languages: _strings(j['languages']),
      chatPollMs: _int(poll['chat_ms'] ?? 1500),
      astroPollMs: _int(poll['astro_ms'] ?? 3000),
      callPollMs: _int(poll['call_ms'] ?? 2000),
    );
  }
}

class Astrologer {
  final int id;
  final String name;
  final String? photo;
  final String? gender;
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
  final bool chatEnabled;
  final bool callEnabled;
  final bool online;
  final bool busy;
  final List<Review> reviews;

  Astrologer({
    required this.id,
    required this.name,
    this.photo,
    this.gender,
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
    this.chatEnabled = true,
    this.callEnabled = true,
    this.online = false,
    this.busy = false,
    this.reviews = const [],
  });

  factory Astrologer.fromJson(Map<String, dynamic> j) => Astrologer(
        id: _int(j['id']),
        name: j['name'] ?? '',
        photo: j['photo'],
        gender: j['gender'],
        experienceYears: _int(j['experience_years']),
        languages: _strings(j['languages']),
        skills: _strings(j['skills']),
        shortBio: j['short_bio'],
        bio: j['bio'],
        chatRate: _double(j['chat_rate']),
        callRate: _double(j['call_rate']),
        isFree: j['is_free'] != false,
        rating: _double(j['rating']),
        ratingCount: _int(j['rating_count']),
        totalConsultations: _int(j['total_consultations']),
        chatEnabled: j['chat_enabled'] != false,
        callEnabled: j['call_enabled'] != false,
        online: j['online'] == true,
        busy: j['busy'] == true,
        reviews: (j['reviews'] as List? ?? []).map((e) => Review.fromJson(Map<String, dynamic>.from(e))).toList(),
      );
}

class Review {
  final String name;
  final int rating;
  final String? comment;
  final DateTime? createdAt;

  Review({required this.name, required this.rating, this.comment, this.createdAt});

  factory Review.fromJson(Map<String, dynamic> j) =>
      Review(name: j['name'] ?? '', rating: _int(j['rating']), comment: j['comment'], createdAt: _date(j['created_at']));
}

class ChatMessage {
  final int id;
  final String sender; // user | astrologer | system
  final String body;
  final DateTime createdAt;
  final bool pending;

  ChatMessage({required this.id, required this.sender, required this.body, required this.createdAt, this.pending = false});

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: _int(j['id']),
        sender: j['sender'] ?? 'system',
        body: j['body'] ?? '',
        createdAt: _date(j['created_at']) ?? DateTime.now(),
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
    final last = j['last_message'] as Map?;
    return Conversation(
      id: _int(j['id']),
      peer: Map<String, dynamic>.from(j['peer'] ?? {}),
      lastMessage: last?['body'],
      lastSender: last?['sender'],
      lastAt: _date(last?['created_at']),
      unread: _int(j['unread']),
      hasActiveChat: j['has_active_chat'] == true,
    );
  }
}

class Consultation {
  final int id;
  final String type; // chat | video
  final String status;
  final String billingMode;
  final int durationSeconds;
  final DateTime? createdAt;
  final int? rating;
  final int? conversationId;
  final Map<String, dynamic> peer;

  Consultation({
    required this.id,
    required this.type,
    required this.status,
    this.billingMode = 'free',
    this.durationSeconds = 0,
    this.createdAt,
    this.rating,
    this.conversationId,
    this.peer = const {},
  });

  factory Consultation.fromJson(Map<String, dynamic> j) => Consultation(
        id: _int(j['id']),
        type: j['type'] ?? 'chat',
        status: j['status'] ?? '',
        billingMode: j['billing_mode'] ?? 'free',
        durationSeconds: _int(j['duration_seconds']),
        createdAt: _date(j['created_at']),
        rating: j['rating'] == null ? null : _int(j['rating']),
        conversationId: j['conversation_id'] == null ? null : _int(j['conversation_id']),
        peer: Map<String, dynamic>.from(j['peer'] ?? {}),
      );
}

String formatDuration(int seconds) {
  if (seconds < 60) return '$seconds sec';
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return s == 0 ? '$m min' : '$m min $s sec';
}
