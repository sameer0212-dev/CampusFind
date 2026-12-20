import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/app_user.dart';
import '../models/item_location.dart';
import '../models/lost_found_item.dart';
import '../services/ai_matching_service.dart';
import '../services/ai_safety_service.dart';
import '../services/item_service.dart';
import '../services/location_service.dart';
import '../theme/theme_decorations.dart';
import '../utils/privacy_validator.dart';
import '../widgets/item_badges.dart';
import '../widgets/item_image_view.dart';
import '../widgets/item_location_widgets.dart';

/// Screen for submitting a new Lost/Found item report or editing an existing one.
class ReportItemScreen extends StatefulWidget {
  const ReportItemScreen({
    super.key,
    required this.currentUser,
    this.itemService,
    this.imagePicker,
    this.aiMatchingService,
    this.locationService,
    this.initialType = LostFoundItem.typeLost,
    this.existingItem,
    this.initialVerificationQuestion,
    this.initialVerificationAnswer,
  });

  final AppUser currentUser;
  final ItemService? itemService;
  final ImagePicker? imagePicker;
  final AiMatchingService? aiMatchingService;
  final LocationService? locationService;
  final String initialType;
  final LostFoundItem? existingItem;
  final String? initialVerificationQuestion;
  final String? initialVerificationAnswer;

  @override
  State<ReportItemScreen> createState() => _ReportItemScreenState();
}

class _ReportItemScreenState extends State<ReportItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _verificationQuestionController = TextEditingController();
  final _verificationAnswerController = TextEditingController();

  late String _selectedType;
  String? _selectedCategory;
  String? _selectedLocation;
  DateTime _incidentDate = DateTime.now();

  XFile? _selectedImageFile;
  String? _compressedDataUri;
  int? _compressedKilobytes;
  bool _clearedExistingImage = false;
  bool _isCompressingImage = false;
  bool _isCheckingPhoto = false;
  bool _isPhotoSensitive = false;
  String? _photoPrivacyWarning;
  Uint8List? _selectedImageBytes;
  bool _isSubmitting = false;
  bool _isAiFilling = false;
  String? _submitError;
  ItemLocation? _selectedLocationPin;
  bool _didChangeLocationPin = false;

  late final AiSafetyService _aiSafetyService = AiSafetyService();

  late final ItemService _resolvedItemService =
      widget.itemService ?? ItemService();
  late final ImagePicker _resolvedImagePicker =
      widget.imagePicker ?? ImagePicker();
  late final AiMatchingService _resolvedAiService =
      widget.aiMatchingService ?? AiMatchingService();

  ItemService get _itemService => _resolvedItemService;
  ImagePicker get _imagePicker => _resolvedImagePicker;
  AiMatchingService get _aiService => _resolvedAiService;

  bool get _isEditing => widget.existingItem != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingItem;
    if (existing != null) {
      _selectedType = existing.type;
      _titleController.text = existing.title;
      _descriptionController.text = existing.description;
      _selectedCategory = existing.category;
      _selectedLocation = existing.campusLocation;
      _incidentDate = existing.incidentDate;
      if (LostFoundItem.isAllowedImageDataUri(existing.imageUrl)) {
        _compressedDataUri = existing.imageUrl;
        _compressedKilobytes = (existing.imageUrl!.length / 1024).ceil();
      }
      _isPhotoSensitive = existing.isPhotoSensitive;
      _verificationQuestionController.text =
          widget.initialVerificationQuestion ?? '';
      _verificationAnswerController.text =
          widget.initialVerificationAnswer ?? '';
      _selectedLocationPin = existing.location;
    } else {
      _selectedType = LostFoundItem.types.contains(widget.initialType)
          ? widget.initialType
          : LostFoundItem.typeLost;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _verificationQuestionController.dispose();
    _verificationAnswerController.dispose();
    super.dispose();
  }

  Future<void> _pickIncidentDateTime() async {
    final now = DateTime.now();
    final initialDate = _incidentDate.isAfter(now) ? now : _incidentDate;

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
    );
    if (pickedDate == null || !mounted) {
      return;
    }

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_incidentDate),
    );
    if (!mounted) {
      return;
    }

    setState(() {
      _incidentDate = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _incidentDate.hour,
        pickedTime?.minute ?? _incidentDate.minute,
      );
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? file = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (file == null) {
        return;
      }
      if (mounted) {
        setState(() => _isCompressingImage = true);
      }
      final Uint8List bytes = await file.readAsBytes();
      final String dataUri = ItemService.encodeImageBytesToDataUri(bytes);
      final int kb = (dataUri.length / 1024).ceil();
      if (!mounted) {
        return;
      }
      setState(() {
        _selectedImageFile = file;
        _selectedImageBytes = bytes;
        _compressedDataUri = dataUri;
        _compressedKilobytes = kb;
        _clearedExistingImage = false;
        _isCompressingImage = false;
        _isPhotoSensitive = false;
        _photoPrivacyWarning = null;
        _submitError = null;
      });
      if (_selectedType == LostFoundItem.typeFound) {
        if (mounted) setState(() => _isCheckingPhoto = true);
        final privacy = await _aiSafetyService.checkFoundItemPhoto(
          bytes,
          category: _selectedCategory,
        );
        if (!mounted) return;
        setState(() {
          _isCheckingPhoto = false;
          if (privacy.hasSensitiveInfo || privacy.forceBlur) {
            _photoPrivacyWarning = privacy.reason;
          }
        });
      }
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() => _isCompressingImage = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _isCompressingImage = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not process the selected image. Please try another JPG, PNG, or WebP photo.',
          ),
        ),
      );
    }
  }

  void _clearImage() {
    setState(() {
      _selectedImageFile = null;
      _selectedImageBytes = null;
      _compressedDataUri = null;
      _compressedKilobytes = null;
      _isPhotoSensitive = false;
      _photoPrivacyWarning = null;
      _compressedKilobytes = null;
      _clearedExistingImage = true;
    });
  }

  Future<void> _openLocationPicker() async {
    final picked = await showLocationPickerScreen(
      context,
      initialLocation: _selectedLocationPin,
      defaultLabel: _selectedLocation,
      locationService: widget.locationService,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedLocationPin = picked;
      _didChangeLocationPin = true;
    });
  }

  void _removeLocationPin() {
    setState(() {
      _selectedLocationPin = null;
      _didChangeLocationPin = true;
    });
  }

  Future<void> _autoFillWithAi() async {
    if (_isSubmitting || _isAiFilling) {
      return;
    }

    final rawParts = <String>[
      _titleController.text.trim(),
      _descriptionController.text.trim(),
    ].where((part) => part.isNotEmpty).toList();

    if (rawParts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a few rough words in Title or Description first, then tap AI Auto-Fill.',
          ),
        ),
      );
      return;
    }

    setState(() => _isAiFilling = true);
    try {
      final suggestion = await _aiService.suggestItemDraft(
        rawText: rawParts.join('. '),
      );
      if (!mounted) return;

      setState(() {
        if (suggestion.cleanedTitle.isNotEmpty) {
          _titleController.text = suggestion.cleanedTitle;
        }
        if (suggestion.improvedDescription.isNotEmpty) {
          _descriptionController.text = suggestion.improvedDescription;
        }
        if (LostFoundItem.categories.contains(suggestion.suggestedCategory)) {
          _selectedCategory = suggestion.suggestedCategory;
        }
        if (LostFoundItem.campusLocations.contains(
          suggestion.suggestedLocation,
        )) {
          _selectedLocation = suggestion.suggestedLocation;
        }
        _isAiFilling = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Draft fields auto-filled with Gemini AI. Feel free to edit anything.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isAiFilling = false);
      final message = e is AiServiceException
          ? e.message
          : 'AI service unavailable right now. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    final privateQuestion = _selectedType == LostFoundItem.typeFound
        ? _verificationQuestionController.text.trim()
        : '';
    final privateAnswer = _selectedType == LostFoundItem.typeFound
        ? _verificationAnswerController.text.trim()
        : '';

    if (_selectedType == LostFoundItem.typeFound) {
      final violations = PrivacyValidator.findViolations(
        '${_titleController.text}\n${_descriptionController.text}',
      );
      if (violations.isNotEmpty) {
        setState(() {
          _isSubmitting = false;
          _submitError =
              'Privacy block: ${violations.join(' ')} Please remove sensitive details before posting.';
        });
        return;
      }

      if (privateQuestion.isNotEmpty || _descriptionController.text.trim().isNotEmpty) {
        final quality = await _aiSafetyService.checkVerificationQuality(
          category: _selectedCategory ?? 'Other',
          description: _descriptionController.text.trim(),
          verificationQuestion: privateQuestion,
          imageBytes: _selectedImageBytes,
        );
        if (!mounted) return;
        if (quality.hasSensitiveText) {
          setState(() {
            _isSubmitting = false;
            _submitError = quality.textReason.isNotEmpty
                ? 'Privacy block: ${quality.textReason}'
                : 'Privacy block: Remove sensitive personal/financial info from the description.';
          });
          return;
        }
        if (quality.isSpoilable && privateQuestion.isNotEmpty) {
          setState(() {
            _isSubmitting = false;
            _submitError = quality.suggestion.isNotEmpty
                ? 'Weak verification question: ${quality.suggestion}'
                : 'Your verification question can be answered from the photo or description. Please make it harder to guess.';
          });
          return;
        }
      }
    }

    try {
      if (_isEditing) {
        final existing = widget.existingItem!;
        final updatedItem = existing.copyWith(
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          category: _selectedCategory!,
          campusLocation: _selectedLocation!,
          incidentDate: _incidentDate,
          imageUrl: _compressedDataUri,
          clearImageUrl: _clearedExistingImage || _compressedDataUri == null,
          isPhotoSensitive:
              _selectedType == LostFoundItem.typeFound && _isPhotoSensitive,
          isPriority: widget.currentUser.role.isFaculty &&
              _selectedType == LostFoundItem.typeLost,
          posterPoints: widget.currentUser.points,
          location: _selectedLocationPin,
          clearLocation: _selectedLocationPin == null,
        );
        await _itemService.updateItem(
          updatedItem,
          imageFile: _compressedDataUri == null ? _selectedImageFile : null,
          clearImage: _clearedExistingImage && _selectedImageFile == null,
          verificationQuestion: privateQuestion,
          verificationAnswer: privateAnswer,
          updateVerification: _selectedType == LostFoundItem.typeFound,
          updateLocation: _didChangeLocationPin,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Item report updated.')),
        );
        Navigator.of(context).pop(true);
        return;
      }

      final newItem = LostFoundItem(
        id: '',
        type: _selectedType,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _selectedCategory!,
        campusLocation: _selectedLocation!,
        incidentDate: _incidentDate,
        imageUrl: _compressedDataUri,
        isPhotoSensitive:
            _selectedType == LostFoundItem.typeFound && _isPhotoSensitive,
        isPriority: widget.currentUser.role.isFaculty &&
            _selectedType == LostFoundItem.typeLost,
        posterPoints: widget.currentUser.points,
        status: LostFoundItem.statusOpen,
        postedByUid: widget.currentUser.uid,
        postedByName: widget.currentUser.displayName.isNotEmpty
            ? widget.currentUser.displayName
            : widget.currentUser.email.split('@').first,
        postedByEmail: widget.currentUser.email,
        location: _selectedLocationPin,
      );

      await _itemService.createItem(
        newItem,
        imageFile: _compressedDataUri == null ? _selectedImageFile : null,
        verificationQuestion: privateQuestion.isNotEmpty ? privateQuestion : null,
        verificationAnswer: privateAnswer.isNotEmpty ? privateAnswer : null,
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _selectedType == LostFoundItem.typeLost
                ? 'Lost item report published to CampusFind.'
                : 'Found item report published to CampusFind.',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitError = e.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSubmitting = false;
        _submitError =
            'Failed to save report. Please check your connection and try again.';
      });
    }
  }

  String _verificationHintForCategory(String? category) {
    return switch (category) {
      'ID Cards & Documents' =>
        'e.g., Last 4 digits of CNIC or date of birth?',
      'Wallets & Bags' =>
        'e.g., Name one card or item inside that isn\'t visible.',
      'Electronics' =>
        'e.g., Lockscreen wallpaper or last 4 characters of serial number?',
      'Keys' => 'e.g., Keychain charm or exact number of keys?',
      _ => 'e.g., Describe a hidden mark or detail only the owner knows.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Report' : 'Report Item'),
      ),
      body: ThemedBackdrop(
        intensity: 0.65,
        child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      _isEditing ? 'Report Type' : 'What are you reporting?',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<String>(
                      segments: const <ButtonSegment<String>>[
                        ButtonSegment<String>(
                          value: LostFoundItem.typeLost,
                          icon: Icon(Icons.search_off_rounded),
                          label: Text('I Lost an Item'),
                        ),
                        ButtonSegment<String>(
                          value: LostFoundItem.typeFound,
                          icon: Icon(Icons.where_to_vote_rounded),
                          label: Text('I Found an Item'),
                        ),
                      ],
                      selected: <String>{_selectedType},
                      onSelectionChanged: (_isSubmitting || _isEditing)
                          ? null
                          : (selection) {
                              setState(() {
                                _selectedType = selection.first;
                              });
                            },
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer.withValues(
                          alpha: 0.28,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'Type rough notes in Title or Description, then tap AI Auto-Fill.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilledButton.tonalIcon(
                            onPressed: (_isSubmitting || _isAiFilling)
                                ? null
                                : _autoFillWithAi,
                            icon: _isAiFilling
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 18,
                                  ),
                            label: Text(
                              _isAiFilling ? 'Auto-Filling...' : 'AI Auto-Fill',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_submitError != null) ...<Widget>[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.error_outline_rounded,
                              color: colorScheme.onErrorContainer,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _submitError!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _titleController,
                      enabled: !_isSubmitting,
                      maxLength: 80,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Item Title',
                        hintText: 'e.g., Blue HP Laptop Sleeve or AU Student ID',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.title_rounded),
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.isEmpty) {
                          return 'Please enter an item title.';
                        }
                        if (trimmed.length < 3) {
                          return 'Title must be at least 3 characters.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      key: ValueKey<String?>('category_$_selectedCategory'),
                      initialValue: _selectedCategory,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      items: LostFoundItem.categories
                          .map(
                            (category) => DropdownMenuItem<String>(
                              value: category,
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    iconForItemCategory(category),
                                    size: 18,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(category),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _isSubmitting
                          ? null
                          : (value) => setState(() => _selectedCategory = value),
                      validator: (value) => value == null || value.isEmpty
                          ? 'Please select a category.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      key: ValueKey<String?>('location_$_selectedLocation'),
                      initialValue: _selectedLocation,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Campus Location',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                      items: LostFoundItem.campusLocations
                          .map(
                            (location) => DropdownMenuItem<String>(
                              value: location,
                              child: Text(
                                location,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _isSubmitting
                          ? null
                          : (value) => setState(() => _selectedLocation = value),
                      validator: (value) => value == null || value.isEmpty
                          ? 'Please select a campus location.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    Card(
                      elevation: 0,
                      color: colorScheme.surfaceContainerLow,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: colorScheme.outlineVariant),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Icon(
                                  Icons.map_outlined,
                                  size: 18,
                                  color: colorScheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Map Pin (Optional)',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            if (_selectedLocationPin != null) ...<Widget>[
                              Text(
                                _selectedLocationPin!.displayLabel,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _selectedLocationPin!.coordinatesText,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ] else
                              Text(
                                'Optionally pin the exact spot on Google Maps using GPS or manual selection.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                OutlinedButton.icon(
                                  onPressed: _isSubmitting
                                      ? null
                                      : _openLocationPicker,
                                  icon: Icon(
                                    _selectedLocationPin == null
                                        ? Icons.add_location_alt_outlined
                                        : Icons.edit_location_alt_outlined,
                                    size: 18,
                                  ),
                                  label: Text(
                                    _selectedLocationPin == null
                                        ? 'Add Location on Map'
                                        : 'Change Location',
                                  ),
                                ),
                                if (_selectedLocationPin != null)
                                  TextButton.icon(
                                    onPressed: _isSubmitting
                                        ? null
                                        : _removeLocationPin,
                                    style: TextButton.styleFrom(
                                      foregroundColor: colorScheme.error,
                                    ),
                                    icon: const Icon(
                                      Icons.location_off_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('Remove Location'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    InkWell(
                      onTap: _isSubmitting ? null : _pickIncidentDateTime,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: _selectedType == LostFoundItem.typeLost
                              ? 'When was it lost?'
                              : 'When was it found?',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.event_rounded),
                          suffixIcon: const Icon(Icons.edit_calendar_outlined),
                        ),
                        child: Text(
                          formatDateTime(_incidentDate),
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _descriptionController,
                      enabled: !_isSubmitting,
                      minLines: 4,
                      maxLines: 6,
                      maxLength: 500,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText:
                            'Describe color, brand, room/floor details, or distinguishing marks...',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.isEmpty) {
                          return 'Please provide a brief description.';
                        }
                        if (trimmed.length < 10) {
                          return 'Description must be at least 10 characters.';
                        }
                        return null;
                      },
                    ),
                    if (_selectedType == LostFoundItem.typeFound) ...<Widget>[
                      const SizedBox(height: 16),
                      Card(
                        elevation: 0,
                        color: colorScheme.surfaceContainerLow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: colorScheme.outlineVariant),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.lock_outline_rounded,
                                    size: 18,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Private Verification Question (Optional)',
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Stored separately from public item listings. Claimants will answer this when submitting a claim; your expected answer stays visible only to you and staff.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _verificationQuestionController,
                                enabled: !_isSubmitting,
                                maxLength: 250,
                                decoration: InputDecoration(
                                  labelText: 'Question for Claimant',
                                  hintText: _verificationHintForCategory(
                                    _selectedCategory,
                                  ),
                                  border: const OutlineInputBorder(),
                                ),
                                validator: (value) {
                                  final trimmed = value?.trim() ?? '';
                                  if (trimmed.isNotEmpty && trimmed.length < 5) {
                                    return 'Question must be at least 5 characters.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _verificationAnswerController,
                                enabled: !_isSubmitting,
                                maxLength: 250,
                                decoration: const InputDecoration(
                                  labelText: 'Expected Answer (Private)',
                                  hintText:
                                      'Only visible to you and campus moderators',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'Item Photo (Optional)',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      elevation: 0,
                      color: colorScheme.surfaceContainerLowest,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(color: colorScheme.outlineVariant),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Stack(
                              children: <Widget>[
                                ItemImageView(
                                  imageUrl: _compressedDataUri,
                                  category: _selectedCategory ?? 'Other',
                                  height: 190,
                                  width: double.infinity,
                                  borderRadius: BorderRadius.circular(14),
                                  blurSensitive: _isPhotoSensitive,
                                ),
                                if (_isCompressingImage || _isCheckingPhoto)
                                  Positioned.fill(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.45,
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (_compressedDataUri != null)
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: IconButton.filledTonal(
                                      onPressed: _isSubmitting
                                          ? null
                                          : _clearImage,
                                      tooltip: 'Remove photo',
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                                  ),
                                if (_compressedKilobytes != null)
                                  Positioned(
                                    left: 10,
                                    bottom: 10,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.65,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        'Compressed • EXIF stripped • $_compressedKilobytes KB',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (_photoPrivacyWarning != null &&
                                _selectedType == LostFoundItem.typeFound &&
                                _compressedDataUri != null) ...<Widget>[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: colorScheme.errorContainer
                                      .withValues(alpha: 0.7),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: colorScheme.error
                                        .withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Icon(
                                          Icons.privacy_tip_outlined,
                                          size: 18,
                                          color: colorScheme.onErrorContainer,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _isPhotoSensitive
                                                ? 'Photo will be blurred on the public feed.'
                                                : 'Sensitive info detected: $_photoPrivacyWarning',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                              color:
                                                  colorScheme.onErrorContainer,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: <Widget>[
                                        if (!_isPhotoSensitive)
                                          FilledButton.tonalIcon(
                                            onPressed: _isSubmitting
                                                ? null
                                                : () => setState(
                                                      () => _isPhotoSensitive =
                                                          true,
                                                    ),
                                            icon: const Icon(
                                              Icons.blur_on_rounded,
                                              size: 18,
                                            ),
                                            label: const Text(
                                              'Blur Photo on Feed',
                                            ),
                                          ),
                                        OutlinedButton.icon(
                                          onPressed: _isSubmitting
                                              ? null
                                              : _clearImage,
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                          ),
                                          label: const Text(
                                            'Retake / Remove Photo',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: <Widget>[
                                OutlinedButton.icon(
                                  onPressed:
                                      (_isSubmitting || _isCompressingImage)
                                      ? null
                                      : () => _pickImage(ImageSource.gallery),
                                  icon: const Icon(Icons.photo_library_outlined),
                                  label: Text(
                                    _compressedDataUri == null
                                        ? 'Choose Photo'
                                        : 'Change Photo',
                                  ),
                                ),
                                if (!kIsWeb)
                                  OutlinedButton.icon(
                                    onPressed:
                                        (_isSubmitting || _isCompressingImage)
                                        ? null
                                        : () => _pickImage(ImageSource.camera),
                                    icon: const Icon(
                                      Icons.photo_camera_outlined,
                                    ),
                                    label: const Text('Take Photo'),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Photos are compressed on your device (JPG/PNG/WebP, max 10 MB) and location/EXIF metadata is automatically removed before saving.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _isSubmitting ? null : _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      icon: _isSubmitting
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colorScheme.onPrimary,
                              ),
                            )
                          : Icon(
                              _isEditing
                                  ? Icons.save_outlined
                                  : Icons.publish_rounded,
                            ),
                      label: Text(
                        _isSubmitting
                            ? (_isEditing
                                  ? 'Saving Changes...'
                                  : 'Submitting Report...')
                            : (_isEditing ? 'Save Changes' : 'Submit Report'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }
}
