import 'package:flutter/material.dart';

import 'app_theme.dart';

class HerNetPageHeader extends StatelessWidget {
  const HerNetPageHeader({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    super.key,
  });

  final String eyebrow;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(1, 16, 1, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow.toUpperCase(),
          style: const TextStyle(
            color: AppTheme.sky,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: .8,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: AppTheme.ink,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: AppTheme.muted,
            height: 1.4,
          ),
        ),
      ],
    ),
  );
}

class HerNetSectionTitle extends StatelessWidget {
  const HerNetSectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 10),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: AppTheme.ink,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class HerNetInfoCard extends StatelessWidget {
  const HerNetInfoCard({
    required this.icon,
    required this.title,
    required this.description,
    this.color = AppTheme.pale,
    super.key,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(13),
            ),
            child: SizedBox(
              width: 42,
              height: 42,
              child: Icon(icon, color: AppTheme.brand),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(
                  color: AppTheme.ink,
                  fontWeight: FontWeight.w700,
                )),
                const SizedBox(height: 5),
                Text(description, style: const TextStyle(
                  color: AppTheme.muted,
                  fontSize: 12,
                  height: 1.4,
                )),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
