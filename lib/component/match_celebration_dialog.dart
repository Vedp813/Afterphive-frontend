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
    final primaryHobby = sharedHobbies.isNotEmpty
        ? sharedHobbies.first
        : (partner.hobbies.isNotEmpty ? partner.hobbies.first : 'a session');
    final firstName = partner.name.split(' ').first;

    final icebreakers = [
      'Hey $firstName! Down for $primaryHobby after 6 PM this week?',
      'Where do you usually go for $primaryHobby?',
      'Free this evening for a quick game or walk?',
    ];

    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.matchGreenSoft,
                borderRadius: BorderRadius.circular(100),
              ),
              child: const Text(
                "It's a Match",
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.matchGreen,
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Clean Overlapping Portraits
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
                      size: 68,
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(26, 0),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        shape: BoxShape.circle,
                      ),
                      child: UserAvatar(
                        name: partner.name,
                        seed: partner.id + partner.name,
                        preferredHex: partner.avatarColor,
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
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: (sharedHobbies.isNotEmpty
                      ? sharedHobbies
                      : [primaryHobby])
                  .map((h) => HobbyPill(label: h, isShared: true, compact: true))
                  .toList(),
            ),

            const SizedBox(height: 20),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Send a quick icebreaker',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            ...icebreakers.map(
              (msg) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    Navigator.of(context).pop();
                    onOpenChat(msg);
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            msg,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.send_rounded,
                          size: 16,
                          color: AppColors.brand,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Keep Browsing',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      onOpenChat(null);
                    },
                    child: Text('Message $firstName'),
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
