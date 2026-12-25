import 'package:flutter/widgets.dart';

import '../domain/profile_repository.dart';
import '../domain/user_profile.dart';

class ProfileScope extends InheritedModel<bool> {
  const ProfileScope({
    required this.repository,
    this.profile,
    required super.child,
    super.key,
  });

  final ProfileRepository repository;
  final UserProfile? profile;

  static ProfileRepository of(BuildContext context) =>
      InheritedModel.inheritFrom<ProfileScope>(context, aspect: false)!.repository;

  static UserProfile? currentProfileOf(BuildContext context) =>
      InheritedModel.inheritFrom<ProfileScope>(context, aspect: true)!.profile;

  @override
  bool updateShouldNotify(ProfileScope oldWidget) =>
      repository != oldWidget.repository || profile != oldWidget.profile;

  @override
  bool updateShouldNotifyDependent(ProfileScope oldWidget, Set<bool> dependencies) =>
      (dependencies.contains(false) && repository != oldWidget.repository) ||
      (dependencies.contains(true) && profile != oldWidget.profile);
}
