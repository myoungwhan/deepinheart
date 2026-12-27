import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class DocumentCategoryCard extends StatelessWidget {
  final String apiName;
  final bool isRequired;
  final List<Map<String, dynamic>> documents;
  final VoidCallback onUploadTap;
  final ValueChanged<Map<String, dynamic>> onFileTap;
  final ValueChanged<Map<String, dynamic>> onFileLongPress;
  final String Function(Map<String, dynamic> document) formatFileInfo;
  final String Function(String? url) getFileNameFromUrl;

  const DocumentCategoryCard({
    super.key,
    required this.apiName,
    required this.isRequired,
    required this.documents,
    required this.onUploadTap,
    required this.onFileTap,
    required this.onFileLongPress,
    required this.formatFileInfo,
    required this.getFileNameFromUrl,
  });

  @override
  Widget build(BuildContext context) {
    final hasDocuments = documents.isNotEmpty;

    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(top: 16.h),
      padding: EdgeInsets.all(17.w),
      decoration: BoxDecoration(
        color: context.themed(
          const Color(0xFFFFF7ED),
          const Color(0xFF2A2018),
        ),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(
          color: context.themed(
            const Color(0xFFFED7AA),
            const Color(0xFF5C3D1E),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                width: 48.w,
                height: 48.w,
                decoration: BoxDecoration(
                  color: const Color(0xFFFB923C),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Icon(
                  _categoryIcon(apiName),
                  color: Colors.white,
                  size: 22.w,
                ),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: CustomText(
                  text: apiName.tr,
                  fontSize: FontConstants.font_14,
                  weight: FontWeightConstants.semiBold,
                  color: context.themed(const Color(0xFF111827), Colors.white),
                  maxlines: 2,
                ),
              ),
              if (isRequired) ...[
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF97316),
                    borderRadius: BorderRadius.circular(999.r),
                  ),
                  child: CustomText(
                    text: 'Required'.tr,
                    fontSize: FontConstants.font_12,
                    weight: FontWeightConstants.medium,
                    color: Colors.white,
                  ),
                ),
                SizedBox(width: 8.w),
              ],
              GestureDetector(
                onTap: onUploadTap,
                child: Container(
                  width: 32.w,
                  height: 32.w,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF97316),
                    borderRadius: BorderRadius.circular(16.r),
                  ),
                  child: Icon(
                    Icons.file_upload_outlined,
                    color: Colors.white,
                    size: 16.w,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          if (hasDocuments)
            ...documents.map(
              (document) => Padding(
                padding: EdgeInsets.only(bottom: 8.h),
                child: _FileRow(
                  document: document,
                  fileName: getFileNameFromUrl(document['file']?.toString()),
                  metadata: formatFileInfo(document),
                  onTap: () => onFileTap(document),
                  onLongPress: () => onFileLongPress(document),
                ),
              ),
            )
          else
            _EmptyState(apiName: apiName),
        ],
      ),
    );
  }

  IconData _categoryIcon(String name) {
    if (name == 'Bank Account Copy') {
      return Icons.account_balance_outlined;
    }
    return Icons.description_outlined;
  }
}

class _EmptyState extends StatelessWidget {
  final String apiName;

  const _EmptyState({required this.apiName});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            apiName == 'Bank Account Copy'
                ? Icons.account_balance_outlined
                : Icons.description_outlined,
            size: 32.w,
            color: const Color(0xFF9CA3AF),
          ),
          SizedBox(height: 4.h),
          CustomText(
            text: 'No documents uploaded'.tr,
            fontSize: FontConstants.font_12,
            color: const Color(0xFF9CA3AF),
            align: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _FileRow extends StatelessWidget {
  final Map<String, dynamic> document;
  final String fileName;
  final String metadata;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _FileRow({
    required this.document,
    required this.fileName,
    required this.metadata,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _fileTypeColors(fileName);

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(13.w),
        decoration: BoxDecoration(
          color: context.surfaceAltColor(const Color(0xFFF9FAFB)),
          borderRadius: BorderRadius.circular(8.r),
          border: Border.all(
            color: context.borderThemeColor(const Color(0xFFE5E7EB)),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32.w,
              height: 32.w,
              decoration: BoxDecoration(
                color: colors.background,
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Icon(
                _fileIcon(fileName),
                color: colors.foreground,
                size: 16.w,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    text: fileName,
                    fontSize: FontConstants.font_14,
                    weight: FontWeightConstants.medium,
                    color: context.themed(const Color(0xFF111827), Colors.white),
                    maxlines: 1,
                  ),
                  CustomText(
                    text: metadata,
                    fontSize: FontConstants.font_12,
                    color: context.textSecondaryColor(const Color(0xFF6B7280)),
                    maxlines: 1,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _fileIcon(String name) {
    final extension = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    if (extension == 'pdf') return Icons.picture_as_pdf;
    if (['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(extension)) {
      return Icons.image_outlined;
    }
    return Icons.insert_drive_file_outlined;
  }

  _FileTypeColors _fileTypeColors(String name) {
    final extension = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    if (extension == 'pdf') {
      return const _FileTypeColors(
        background: Color(0xFFFEE2E2),
        foreground: Color(0xFFDC2626),
      );
    }
    if (['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(extension)) {
      return const _FileTypeColors(
        background: Color(0xFFDCFCE7),
        foreground: Color(0xFF16A34A),
      );
    }
    return const _FileTypeColors(
      background: Color(0xFFDBEAFE),
      foreground: Color(0xFF2563EB),
    );
  }
}

class _FileTypeColors {
  final Color background;
  final Color foreground;

  const _FileTypeColors({
    required this.background,
    required this.foreground,
  });
}
