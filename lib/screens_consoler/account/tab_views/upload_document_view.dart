import 'dart:io';

import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/screens_consoler/account/tab_views/document_categories.dart';
import 'package:deepinheart/screens_consoler/account/tab_views/widgets/document_category_card.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class UploadDocumentView extends StatefulWidget {
  const UploadDocumentView({Key? key}) : super(key: key);

  @override
  State<UploadDocumentView> createState() => _UploadDocumentViewState();
}

class _UploadDocumentViewState extends State<UploadDocumentView> {
  final ImagePicker _imagePicker = ImagePicker();
  List<Map<String, dynamic>> _uploadedDocuments = [];
  bool _isLoading = false;

  static const int _maxFileSizeBytes = 10 * 1024 * 1024;

  @override
  void initState() {
    super.initState();
    _loadUploadedDocuments();
  }

  Future<void> _loadUploadedDocuments() async {
    setState(() => _isLoading = true);

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final documents = await userViewModel.getUploadedDocuments();
      if (!mounted) return;
      setState(() {
        _uploadedDocuments = documents;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      debugPrint('Error loading documents: $e');
    }
  }

  Map<String, List<Map<String, dynamic>>> get _groupedDocuments =>
      DocumentCategories.groupByCategory(_uploadedDocuments);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.themed(
        const Color(0xFFF9FAFB),
        darkScaffoldColor,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderCard(),
                  ...DocumentCategories.all.map(
                    (category) => DocumentCategoryCard(
                      apiName: category.apiName,
                      isRequired: category.isRequired,
                      documents: _groupedDocuments[category.apiName] ?? [],
                      onUploadTap: () =>
                          _showUploadOptionsWithType(category.apiName),
                      onFileTap: (document) =>
                          _openFileUrl(document['file']?.toString()),
                      onFileLongPress: (document) => _deleteDocument(
                        document['id']?.toString() ?? '',
                      ),
                      formatFileInfo: _formatFileInfo,
                      getFileNameFromUrl: _getFileNameFromUrl,
                    ),
                  ),
                  SizedBox(height: 16.h),
                  _buildInformationNote(),
                ],
              ),
            ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(25.w),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: context.borderThemeColor(const Color(0xFFE5E7EB)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomText(
            text: 'Upload Credentials'.tr,
            fontSize: FontConstants.font_18,
            weight: FontWeightConstants.semiBold,
            color: context.themed(const Color(0xFF111827), Colors.white),
          ),
          SizedBox(height: 16.h),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(17.w),
            decoration: BoxDecoration(
              color: context.themed(
                const Color(0xFFEFF6FF),
                const Color(0xFF1A2536),
              ),
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(
                color: context.themed(
                  const Color(0xFFBFDBFE),
                  const Color(0xFF1E3A5F),
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomText(
                  text:
                      'Please upload the required documents for counselor activities including certifications, experience, education, and training records. Documents will be approved after admin review.'
                          .tr,
                  fontSize: FontConstants.font_14,
                  color: context.themed(
                    const Color(0xFF1E40AF),
                    const Color(0xFF93C5FD),
                  ),
                  maxlines: 5,
                ),
                SizedBox(height: 8.h),
                CustomText(
                  text: 'Allowed file formats: PDF, JPG, PNG'.tr,
                  fontSize: FontConstants.font_12,
                  color: context.themed(
                    const Color(0xFF2563EB),
                    const Color(0xFF60A5FA),
                  ),
                ),
                CustomText(
                  text: 'Maximum file size: 10MB'.tr,
                  fontSize: FontConstants.font_12,
                  color: context.themed(
                    const Color(0xFF2563EB),
                    const Color(0xFF60A5FA),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInformationNote() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(17.w),
      decoration: BoxDecoration(
        color: context.themed(
          const Color(0xFFEFF6FF),
          const Color(0xFF1A2536),
        ),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: context.themed(
            const Color(0xFFBFDBFE),
            const Color(0xFF1E3A5F),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            size: 18.w,
            color: context.themed(
              const Color(0xFF2563EB),
              const Color(0xFF60A5FA),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: CustomText(
              text:
                  'Once approved by admin, you will be able to conduct counseling activities normally.'
                      .tr,
              fontSize: FontConstants.font_14,
              color: context.themed(
                const Color(0xFF1E40AF),
                const Color(0xFF93C5FD),
              ),
              maxlines: 4,
            ),
          ),
        ],
      ),
    );
  }

  void _showUploadOptionsWithType(String documentType) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20.r),
            topRight: Radius.circular(20.r),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: EdgeInsets.only(top: 12.h),
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: context.borderThemeColor(Colors.grey[300]),
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(24.w),
              child: Column(
                children: [
                  CustomText(
                    text: '${'Upload Document'.tr} - ${documentType.tr}',
                    fontSize: FontConstants.font_18,
                    weight: FontWeightConstants.semiBold,
                    color: context.textPrimaryColor,
                    align: TextAlign.center,
                    maxlines: 2,
                  ),
                  UIHelper.verticalSpaceMd,
                  _buildUploadOption(
                    icon: Icons.camera_alt,
                    title: 'Take Photo'.tr,
                    subtitle: 'Capture document with camera'.tr,
                    onTap: () {
                      Navigator.pop(context);
                      _takeDocumentPhotoWithType(documentType);
                    },
                  ),
                  UIHelper.verticalSpaceSm,
                  _buildUploadOption(
                    icon: Icons.photo_library,
                    title: 'Choose from Gallery'.tr,
                    subtitle: 'Select document from gallery'.tr,
                    onTap: () {
                      Navigator.pop(context);
                      _pickFromGalleryWithType(documentType);
                    },
                  ),
                  UIHelper.verticalSpaceSm,
                  _buildUploadOption(
                    icon: Icons.attach_file,
                    title: 'Choose File'.tr,
                    subtitle: 'Select PDF or image file'.tr,
                    onTap: () {
                      Navigator.pop(context);
                      _pickFileWithType(documentType);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: context.surfaceAltColor(Colors.grey[50]!),
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: context.borderThemeColor(Colors.grey[200]!)),
        ),
        child: Row(
          children: [
            Container(
              width: 48.w,
              height: 48.w,
              decoration: BoxDecoration(
                color: primaryColorConsulor,
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(icon, color: Colors.white, size: 24.w),
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    text: title,
                    fontSize: FontConstants.font_16,
                    weight: FontWeightConstants.medium,
                    color: context.textPrimaryColor,
                  ),
                  CustomText(
                    text: subtitle,
                    fontSize: FontConstants.font_12,
                    color: context.textSecondaryColor(Colors.grey[600]!),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: Colors.grey[400], size: 16.w),
          ],
        ),
      ),
    );
  }

  Future<void> _takeDocumentPhotoWithType(String documentType) async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 1920,
        maxHeight: 1080,
      );
      if (image != null) {
        await _processUploadedFile(
          image.path,
          image.name,
          preSelectedType: documentType,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error'.tr,
        '${'Failed to capture image: '.tr}$e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  Future<void> _pickFromGalleryWithType(String documentType) async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1920,
        maxHeight: 1080,
      );
      if (image != null) {
        await _processUploadedFile(
          image.path,
          image.name,
          preSelectedType: documentType,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error'.tr,
        '${'Failed to pick image: '.tr}$e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  Future<void> _pickFileWithType(String documentType) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        final file = result.files.single;
        await _processUploadedFile(
          file.path!,
          file.name,
          preSelectedType: documentType,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error'.tr,
        '${'Failed to pick file: '.tr}$e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  Future<void> _processUploadedFile(
    String filePath,
    String fileName, {
    required String preSelectedType,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      Get.snackbar(
        'Error'.tr,
        'Please upload a document first'.tr,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    final fileSize = await file.length();
    if (fileSize > _maxFileSizeBytes) {
      Get.snackbar(
        'Error'.tr,
        'File size exceeds 10MB limit'.tr,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    final documents = [
      {'filePath': filePath, 'name': preSelectedType},
    ];

    final userViewModel = Provider.of<UserViewModel>(context, listen: false);
    final result = await userViewModel.uploadDocuments(context, documents);

    if (result != null) {
      await _loadUploadedDocuments();
    }
  }

  Future<void> _deleteDocument(String documentId) async {
    if (documentId.isEmpty) return;

    final confirmed = await _showDeleteConfirmationDialog();
    if (confirmed != true) return;

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final success = await userViewModel.deleteDocument(documentId);

      if (success) {
        await _loadUploadedDocuments();
        Get.snackbar(
          'Deleted'.tr,
          'Document deleted successfully'.tr,
          backgroundColor: primaryColorConsulor,
          colorText: Colors.white,
        );
      } else {
        Get.snackbar(
          'Error'.tr,
          'Failed to delete document'.tr,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error'.tr,
        '${'Failed to delete document: '.tr}${e.toString()}',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  Future<bool?> _showDeleteConfirmationDialog() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.delete_outline, size: 30.w, color: Colors.red),
              SizedBox(height: 16.h),
              CustomText(
                text: 'Delete Document'.tr,
                fontSize: FontConstants.font_18,
                weight: FontWeightConstants.bold,
                align: TextAlign.center,
              ),
              SizedBox(height: 12.h),
              CustomText(
                text:
                    'Are you sure you want to delete this document? This action cannot be undone.'
                        .tr,
                fontSize: FontConstants.font_14,
                color: context.textSecondaryColor(Colors.grey[600]!),
                align: TextAlign.center,
                maxlines: 3,
              ),
              SizedBox(height: 24.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: CustomText(text: 'Cancel'.tr),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                      ),
                      child: CustomText(
                        text: 'Delete'.tr,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getFileNameFromUrl(String? url) {
    if (url == null || url.isEmpty) return 'Unknown File'.tr;

    try {
      final uri = Uri.parse(url);
      final filename = uri.path.split('/').last;
      return filename.isNotEmpty ? filename : 'Unknown File'.tr;
    } catch (_) {
      final filename = url.split('/').last;
      return filename.isNotEmpty ? filename : 'Unknown File'.tr;
    }
  }

  String _formatFileInfo(Map<String, dynamic> document) {
    final rawDate =
        (document['created_at'] ?? document['uploadDate'] ?? '').toString();
    final rawSize =
        (document['file_size'] ?? document['fileSize'] ?? '').toString();

    final formattedDate = _formatDocumentDate(rawDate);
    final formattedSize = _formatDocumentSize(rawSize);

    if (formattedDate.isNotEmpty && formattedSize.isNotEmpty) {
      return '$formattedDate • $formattedSize';
    }
    if (formattedDate.isNotEmpty) return formattedDate;
    if (formattedSize.isNotEmpty) return formattedSize;
    return 'No additional info'.tr;
  }

  String _formatDocumentDate(String rawDate) {
    if (rawDate.isEmpty) return '';
    try {
      final parsed = DateTime.parse(rawDate);
      return DateFormat('yyyy.MM.dd HH:mm').format(parsed.toLocal());
    } catch (_) {
      return rawDate;
    }
  }

  String _formatDocumentSize(String rawSize) {
    if (rawSize.isEmpty) return '';
    if (rawSize.toUpperCase().contains('MB') ||
        rawSize.toUpperCase().contains('KB') ||
        rawSize.toUpperCase().contains('GB')) {
      return rawSize;
    }
    final bytes = int.tryParse(rawSize);
    if (bytes == null) return rawSize;
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)}KB';
    }
    return '${bytes}B';
  }

  Future<void> _openFileUrl(String? url) async {
    if (url == null || url.isEmpty) {
      Get.snackbar(
        'Error'.tr,
        'File URL not available'.tr,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    try {
      final uri = Uri.parse(url);
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      Get.snackbar(
        'Error'.tr,
        '${'Failed to open file: '.tr}${e.toString()}',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }
}
