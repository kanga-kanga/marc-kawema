import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:logger/logger.dart';
import '../models/user_model.dart';

class AuthService {
  final supabase = Supabase.instance.client;
  final logger = Logger();

  Future<UserModel?> signUp({
    required String email,
    required String password,
    required String username,
    required String role,
  }) async {
    try {
      // Sign up with Supabase Auth
      final authResponse = await supabase.auth.signUp(
        email: email,
        password: password,
      );

      if (authResponse.user == null) {
        throw Exception('Sign up failed');
      }

      // Create user profile
      await supabase.from('profiles').insert({
        'id': authResponse.user!.id,
        'email': email,
        'username': username,
        'role': role,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });

      return UserModel(
        id: authResponse.user!.id,
        email: email,
        username: username,
        role: role,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    } catch (e) {
      logger.e('Sign up error: $e');
      rethrow;
    }
  }

  Future<UserModel?> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final authResponse = await supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (authResponse.user == null) {
        throw Exception('Sign in failed');
      }

      // Get user profile
      final profileData = await supabase
          .from('profiles')
          .select()
          .eq('id', authResponse.user!.id)
          .single();

      return UserModel.fromJson(profileData);
    } catch (e) {
      logger.e('Sign in error: $e');
      rethrow;
    }
  }

  Future<UserModel?> getCurrentUser() async {
    try {
      final session = supabase.auth.currentSession;
      if (session == null) return null;

      final profileData = await supabase
          .from('profiles')
          .select()
          .eq('id', session.user.id)
          .single();

      return UserModel.fromJson(profileData);
    } catch (e) {
      logger.e('Get current user error: $e');
      return null;
    }
  }

  Future<void> signOut() async {
    try {
      await supabase.auth.signOut();
    } catch (e) {
      logger.e('Sign out error: $e');
      rethrow;
    }
  }

  Future<void> updateProfile({
    required String userId,
    required Map<String, dynamic> data,
  }) async {
    try {
      data['updated_at'] = DateTime.now().toIso8601String();
      await supabase
          .from('profiles')
          .update(data)
          .eq('id', userId);
    } catch (e) {
      logger.e('Update profile error: $e');
      rethrow;
    }
  }

  bool get isAuthenticated => supabase.auth.currentSession != null;

  String? get currentUserId => supabase.auth.currentUser?.id;
}
