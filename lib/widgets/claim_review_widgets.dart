import 'package:flutter/material.dart';

import '../models/item_claim.dart';
import '../theme/campus_theme_tokens.dart';
import 'item_badges.dart';

/// Result from [showClaimReviewDialog].
class ClaimReviewDialogResult {
  const ClaimReviewDialogResult({required this.confirmed, this.reviewerNote});

  final bool confirmed;
  final String? reviewerNote;
}

/// Prompts the reviewer (poster, moderator, or admin) for an optional audit note
/// before approving or rejecting a claim.
Future<ClaimReviewDialogResult?> showClaimReviewDialog(
  BuildContext context, {
  required bool isApprove,
  required String claimantName,
}) {
  return showDialog<ClaimReviewDialogResult>(
    context: context,
    builder: (dialogContext) => _ClaimReviewDialog(
      isApprove: isApprove,
      claimantName: claimantName,
    ),
  );
}

class _ClaimReviewDialog extends StatefulWidget {
  const _ClaimReviewDialog({
    required this.isApprove,
    required this.claimantName,
  });

  final bool isApprove;
  final String claimantName;

  @override
  State<_ClaimReviewDialog> createState() => _ClaimReviewDialogState();
}

class _ClaimReviewDialogState extends State<_ClaimReviewDialog> {
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final title = widget.isApprove ? 'Approve Handoff?' : 'Reject Claim?';
    final description = widget.isApprove
        ? 'Approving ${widget.claimantName}\'s claim will mark this item as Resolved and automatically reject any other pending claims.'
        : 'Rejecting ${widget.claimantName}\'s claim will notify them in My Activity. If no other pending claims remain, the item reopens.';

    return AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(description),
            const SizedBox(height: 14),
            TextField(
              controller: _noteController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Reviewer Note (Optional)',
                hintText: widget.isApprove
                    ? 'e.g. Verified student ID, handed over at C-Block.'
                    : 'e.g. Serial number did not match item.',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(
            context,
          ).pop(const ClaimReviewDialogResult(confirmed: false)),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final note = _noteController.text.trim();
            Navigator.of(context).pop(
              ClaimReviewDialogResult(
                confirmed: true,
                reviewerNote: note.isEmpty ? null : note,
              ),
            );
          },
          style: widget.isApprove
              ? null
              : FilledButton.styleFrom(
                  backgroundColor: colorScheme.error,
                  foregroundColor: colorScheme.onError,
                ),
          child: Text(
            widget.isApprove ? 'Approve Handoff' : 'Reject Claim',
          ),
        ),
      ],
    );
  }
}

/// Reusable card displaying a submitted [ItemClaim] for posters and staff reviewers.
class ClaimReviewCard extends StatelessWidget {
  const ClaimReviewCard({
    super.key,
    required this.claim,
    this.showItemHeader = false,
    this.isBusy = false,
    this.expectedVerificationAnswer,
    this.onInspectItem,
    this.onApprove,
    this.onReject,
    this.onConfirmHandover,
    this.onReportAbuse,
  });

  final ItemClaim claim;
  final bool showItemHeader;
  final bool isBusy;
  final String? expectedVerificationAnswer;
  final VoidCallback? onInspectItem;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onConfirmHandover;
  final VoidCallback? onReportAbuse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      elevation: 0,
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (showItemHeader) ...<Widget>[
              Row(
                children: <Widget>[
                  ItemTypeBadge(type: claim.itemType),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      claim.itemTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (onInspectItem != null)
                    TextButton.icon(
                      onPressed: onInspectItem,
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: const Text('Inspect'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 10),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        claim.claimantName.isNotEmpty
                            ? claim.claimantName
                            : 'Air University Student',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        claim.claimantEmail,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    ClaimStatusBadge(status: claim.status),
                    const SizedBox(height: 4),
                    Text(
                      formatRelativeTimestamp(claim.createdAt),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Verification Proof',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    claim.verificationDetails,
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (claim.verificationAnswer != null &&
                      claim.verificationAnswer!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer.withValues(
                          alpha: 0.35,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Verification Question Answer',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            claim.verificationAnswer!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (expectedVerificationAnswer != null &&
                              expectedVerificationAnswer!.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 4),
                            Text(
                              'Expected: $expectedVerificationAnswer',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (claim.contactNote != null &&
                      claim.contactNote!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Handoff note: ${claim.contactNote!}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (claim.reviewerNote != null &&
                claim.reviewerNote!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Reviewer Note: ${claim.reviewerNote!}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            if (claim.isApproved) ...<Widget>[
              const SizedBox(height: 10),
              Builder(
                builder: (context) {
                  final tokens = CampusThemeTokens.of(context);
                  final bg = claim.handoverConfirmed
                      ? tokens.handoverDoneBg
                      : tokens.handoverPendingBg;
                  final fg = claim.handoverConfirmed
                      ? tokens.handoverDoneFg
                      : tokens.handoverPendingFg;
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: fg.withValues(alpha: 0.28)),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          claim.handoverConfirmed
                              ? Icons.verified_rounded
                              : Icons.qr_code_2_rounded,
                          size: 16,
                          color: fg,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            claim.handoverConfirmed
                                ? 'Physical handover confirmed'
                                : 'Awaiting physical handover code confirmation',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: fg,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
            if ((claim.isPending && (onApprove != null || onReject != null)) ||
                (claim.isApproved &&
                    !claim.handoverConfirmed &&
                    onConfirmHandover != null) ||
                onReportAbuse != null) ...<Widget>[
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: <Widget>[
                  if (claim.isPending && onApprove != null)
                    FilledButton.icon(
                      onPressed: isBusy ? null : onApprove,
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Approve Handoff'),
                    ),
                  if (claim.isPending && onReject != null)
                    OutlinedButton.icon(
                      onPressed: isBusy ? null : onReject,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.error,
                        side: BorderSide(color: colorScheme.error),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Reject'),
                    ),
                  if (claim.isApproved &&
                      !claim.handoverConfirmed &&
                      onConfirmHandover != null)
                    FilledButton.tonalIcon(
                      onPressed: isBusy ? null : onConfirmHandover,
                      icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                      label: const Text('Confirm Handover'),
                    ),
                  if (onReportAbuse != null)
                    TextButton.icon(
                      onPressed: isBusy ? null : onReportAbuse,
                      style: TextButton.styleFrom(
                        foregroundColor: colorScheme.onSurfaceVariant,
                      ),
                      icon: const Icon(Icons.flag_outlined, size: 16),
                      label: const Text('Report'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
