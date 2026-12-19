import 'package:flutter/material.dart';

import '../models/abuse_report.dart';
import '../models/app_user.dart';
import '../services/abuse_report_service.dart';

/// Opens a dialog letting a verified user submit an abuse report for an item or claim.
Future<bool?> showReportAbuseDialog(
  BuildContext context, {
  required AppUser currentUser,
  required String targetType,
  required String targetId,
  required String targetTitle,
  AbuseReportService? abuseReportService,
}) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => _ReportAbuseDialog(
      currentUser: currentUser,
      targetType: targetType,
      targetId: targetId,
      targetTitle: targetTitle,
      abuseReportService: abuseReportService ?? AbuseReportService(),
    ),
  );
}

class _ReportAbuseDialog extends StatefulWidget {
  const _ReportAbuseDialog({
    required this.currentUser,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    required this.abuseReportService,
  });

  final AppUser currentUser;
  final String targetType;
  final String targetId;
  final String targetTitle;
  final AbuseReportService abuseReportService;

  @override
  State<_ReportAbuseDialog> createState() => _ReportAbuseDialogState();
}

class _ReportAbuseDialogState extends State<_ReportAbuseDialog> {
  final _formKey = GlobalKey<FormState>();
  final _detailsController = TextEditingController();

  late String _selectedReason = widget.targetType == AbuseReport.targetClaim
      ? AbuseReport.reasonSuspiciousClaim
      : AbuseReport.reasonFakeListing;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final safeTitle = widget.targetTitle.trim().length > 120
        ? widget.targetTitle.trim().substring(0, 120)
        : widget.targetTitle.trim();

    final report = AbuseReport(
      id: '',
      targetType: widget.targetType,
      targetId: widget.targetId,
      targetTitle: safeTitle.isNotEmpty ? safeTitle : widget.targetType,
      reason: _selectedReason,
      details: _detailsController.text.trim(),
      reporterUid: widget.currentUser.uid,
      reporterEmail: widget.currentUser.email,
    );

    try {
      await widget.abuseReportService.submitReport(report);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e is AbuseReportException
            ? e.message
            : 'Could not submit report right now. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final label = widget.targetType == AbuseReport.targetClaim
        ? 'Report Suspicious Claim'
        : 'Report Abuse';

    return AlertDialog(
      title: Text(label),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Flag this ${widget.targetType} for CampusFind moderators to review.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _selectedReason,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Reason',
                  border: OutlineInputBorder(),
                ),
                items: AbuseReport.reasons
                    .map(
                      (reason) => DropdownMenuItem<String>(
                        value: reason,
                        child: Text(AbuseReport.labelForReason(reason)),
                      ),
                    )
                    .toList(),
                onChanged: _isSubmitting
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _selectedReason = value);
                        }
                      },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _detailsController,
                enabled: !_isSubmitting,
                minLines: 3,
                maxLines: 5,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Details',
                  hintText: 'Briefly explain why you are reporting this...',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.length < 10) {
                    return 'Please enter at least 10 characters.';
                  }
                  return null;
                },
              ),
              if (_errorMessage != null) ...<Widget>[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _isSubmitting
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSubmitting ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: colorScheme.error,
            foregroundColor: colorScheme.onError,
          ),
          child: Text(_isSubmitting ? 'Submitting...' : 'Submit Report'),
        ),
      ],
    );
  }
}

/// Dialog prompting the poster/staff to enter the claimant's handover code.
Future<String?> showHandoverCodeDialog(
  BuildContext context, {
  required String claimantName,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _HandoverCodeDialog(claimantName: claimantName),
  );
}

class _HandoverCodeDialog extends StatefulWidget {
  const _HandoverCodeDialog({required this.claimantName});

  final String claimantName;

  @override
  State<_HandoverCodeDialog> createState() => _HandoverCodeDialogState();
}

class _HandoverCodeDialogState extends State<_HandoverCodeDialog> {
  final _codeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirm Handover'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Ask ${widget.claimantName} for the 8-character handover code shown on their approved claim card, then enter it below to confirm the item was returned.',
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _codeController,
              textCapitalization: TextCapitalization.characters,
              maxLength: 12,
              decoration: const InputDecoration(
                labelText: 'Handover Code',
                hintText: 'e.g. A7K9M2P4',
                prefixIcon: Icon(Icons.qr_code_2_rounded),
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.length < 6) {
                  return 'Enter the full handover code.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop(_codeController.text.trim().toUpperCase());
            }
          },
          icon: const Icon(Icons.verified_rounded, size: 18),
          label: const Text('Confirm Return'),
        ),
      ],
    );
  }
}
