import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTextStyles {
  static TextStyle get wordmark => GoogleFonts.grandHotel(
        fontSize: 34,
        fontWeight: FontWeight.w400,
        color: AppColors.primaryText,
        letterSpacing: 0.5,
      );

  static TextStyle get xsRegular => GoogleFonts.inter(
        fontSize: 11.5,
        fontWeight: FontWeight.w400,
        color: AppColors.mutedText,
      );

  static TextStyle get xsBold => GoogleFonts.inter(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: AppColors.primaryText,
      );

  static TextStyle get smRegular => GoogleFonts.inter(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        color: AppColors.primaryText,
      );

  static TextStyle get smBold => GoogleFonts.inter(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: AppColors.primaryText,
      );

  static TextStyle get smMuted => GoogleFonts.inter(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        color: AppColors.mutedText,
      );

  static TextStyle get baseRegular => GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: AppColors.primaryText,
      );

  static TextStyle get baseBold => GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: AppColors.primaryText,
      );

  static TextStyle get mdRegular => GoogleFonts.inter(
        fontSize: 17,
        fontWeight: FontWeight.w400,
        color: AppColors.primaryText,
      );

  static TextStyle get mdBold => GoogleFonts.inter(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: AppColors.primaryText,
      );

  static TextStyle get lgBold => GoogleFonts.inter(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppColors.primaryText,
      );

  static TextStyle get xlBold => GoogleFonts.inter(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: AppColors.primaryText,
      );

  static TextStyle get xxlBold => GoogleFonts.inter(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        color: AppColors.primaryText,
      );

  static TextStyle get xxxlBold => GoogleFonts.inter(
        fontSize: 36,
        fontWeight: FontWeight.w700,
        color: AppColors.primaryText,
      );
}
