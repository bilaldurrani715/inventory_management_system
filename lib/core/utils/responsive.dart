class Responsive {
  static bool isMobile(double width) => width < 900;
  static bool isTablet(double width) => width >= 900 && width < 1200;
  static bool isDesktop(double width) => width >= 1200;

  static int gridCount(double width) {
    if (width >= 1400) return 4;
    if (width >= 1100) return 3;
    return 2;
  }
}
