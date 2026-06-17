import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class UserModel {
  final String id;
  final String name;
  final String email;
  final String? rollId;
  final String batch;
  final String? company;
  final String? role;
  final String? bio;
  final String? mobile;
  final String? avatarUrl;
  final int colorIndex;
  final List<String> skills;
  final DateTime createdAt;

  const UserModel({
    required this.id, required this.name, required this.email,
    this.rollId, required this.batch,
    this.company, this.role, this.bio, this.mobile,
    this.avatarUrl, this.colorIndex = 3,
    this.skills = const [], required this.createdAt,
  });

  Color get color => AppColors.avatarColors[colorIndex % AppColors.avatarColors.length];

  String get initials {
    final p = name.trim().split(' ');
    return p.length >= 2 ? '${p[0][0]}${p[1][0]}'.toUpperCase()
        : name.substring(0, name.length.clamp(0, 2)).toUpperCase();
  }

  factory UserModel.fromMap(Map<String, dynamic> m) => UserModel(
    id:         m['id']          as String,
    name:       (m['name']       as String?) ?? '',
    email:      (m['email']      as String?) ?? '',
    rollId:     m['roll_id']     as String?,
    batch:      (m['batch']      as String?) ?? 'PMIT-34',
    company:    m['company']     as String?,
    role:       m['role']        as String?,
    bio:        m['bio']         as String?,
    mobile:     m['mobile']      as String?,
    avatarUrl:  m['avatar_url']  as String?,
    colorIndex: (m['color_index'] as int?) ?? 3,
    skills:     List<String>.from((m['skills'] as List?) ?? []),
    createdAt:  DateTime.parse((m['created_at'] as String?) ?? DateTime.now().toIso8601String()),
  );

  Map<String, dynamic> toMap() => {
    'id': id, 'name': name, 'email': email,
    'roll_id': rollId, 'batch': batch, 'company': company,
    'role': role, 'bio': bio, 'mobile': mobile,
    'avatar_url': avatarUrl, 'color_index': colorIndex, 'skills': skills,
  };

  UserModel copyWith({
    String? name, String? email, String? rollId, String? batch,
    String? company, String? role, String? bio, String? mobile,
    String? avatarUrl, int? colorIndex, List<String>? skills,
  }) => UserModel(
    id: id, createdAt: createdAt,
    name:       name       ?? this.name,
    email:      email      ?? this.email,
    rollId:     rollId     ?? this.rollId,
    batch:      batch      ?? this.batch,
    company:    company    ?? this.company,
    role:       role       ?? this.role,
    bio:        bio        ?? this.bio,
    mobile:     mobile     ?? this.mobile,
    avatarUrl:  avatarUrl  ?? this.avatarUrl,
    colorIndex: colorIndex ?? this.colorIndex,
    skills:     skills     ?? this.skills,
  );
}
