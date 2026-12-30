import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import 'fun_widgets.dart';

class MatchCelebrationDialog extends StatelessWidget {
  final UserProfile me;
  final UserProfile partner;
  final List<String> sharedHobbies;
  final void Function(String? icebreaker) onOpenChat;

  const MatchCelebrationDialog({
    super.key,
    required this.me,
    required this.partner,
    required this.sharedHobbies,
    required this.onOpenChat,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final primaryHobby = sharedHobbies.isNotEmpty
        ? sharedHobbies.first
        : (partner.hobbies.isNotEmpty ? partner.hobbies.first : 'a session');
    final rawFirst = partner.name.trim().split(RegExp(r'\s+')).first;
    final firstName = rawFirst.length > 18
        ? '${rawFirst.substring(0, 16)}…'
        : (rawFirst.isEmpty ? 'Buddy' : rawFirst);
    final displayedHobbies =
        (sharedHobbies.isNotEmpty ? sharedHobbies : [primaryHobby])
            .take(6)
            .toList();
    final extraHobbyCount = sharedHobbies.length - displayedHobbies.length;

    final icebreakers = [
      'Hey $firstName! Down for $primaryHobby after 6 PM this week?',
      'Where do you usually play $primaryHobby?',
      'Free tonight for a quick game or walk?',
    ];

    return Dialog(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: palette.emeraldSoft,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text(
                "It's a Match",
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: palette.emeraldOnSurface,
                ),
              ),
            ),
            const SizedBox(height: 16),

            SizedBox(
              height: 74,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Transform.translate(
                    offset: const Offset(-26, 0),
                    child: UserAvatar(
                      name: me.name,
                      seed: me.id + me.name,
                      preferredHex: me.avatarColor,
                      photoUrl: me.primaryPhoto,
                      size: 68,
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(26, 0),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: palette.card,
                        shape: BoxShape.circle,
                      ),
                      child: UserAvatar(
                        name: partner.name,
                        seed: partner.id + partner.name,
                        preferredHex: partner.avatarColor,
                        photoUrl: partner.primaryPhoto,
                        size: 68,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),
            Text(
              'You & ${partner.name} matched!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                ...displayedHobbies.map(
                  (h) => HobbyPill(label: h, isShared: true, compact: true),
                ),
                if (extraHobbyCount > 0)
                  HobbyPill(
                    label: '+$extraHobbyCount more',
                    isShared: true,
                    compact: true,
                  ),
              ],
            ),

            const SizedBox(height: 18),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Send a 1-tap icebreaker',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            ...icebreakers.map(
              (msg) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  button: true,
                  label: msg,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.of(context).pop();
                      onOpenChat(msg);
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: palette.subtle,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                msg,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.send_rounded,
                              size: 16,
                              color: palette.brandOnSurface,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(120, 48),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Keep Browsing',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    onOpenChat(null);
                  },
                  child: Text(
                    'Message $firstName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
