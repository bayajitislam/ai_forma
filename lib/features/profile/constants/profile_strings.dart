abstract final class ProfileStrings {
  // Common / Actions
  static const String userDefault = 'User';
  static const String notAvailable = 'N/A';
  static const String ok = 'OK';
  static const String cancel = 'CANCEL';
  static const String save = 'SAVE';
  static const String saving = 'SAVING...';
  static const String saveChanges = 'SAVE CHANGES';
  static const String copy = 'Copy';
  static const String success = 'Success';
  static const String error = 'Error';
  static const String required = 'Required';
  static const String delete = 'DELETE';
  static const String logoutButton = 'LOGOUT';
  static const String deleteAccountButton = 'DELETE ACCOUNT';

  // Profile View
  static const String premiumMember = 'Premium Member';
  static const String freeMember = 'Free Member';
  static const String momentumStateDefault = 'Excellent Momentum';
  static const String momentumInsightDefault =
      'Your progress is trending in the right direction. Keep building.';
  static const String personalDetailsOption = 'Personal Details';
  static const String subscriptionOption = 'Subscription';
  static const String pushNotificationsTitle = 'Push Notifications';
  static const String pushNotificationsSubtitle = 'Reminders & scan updates';
  static const String reportAnIssueOption = 'Report an Issue';
  static const String privacyPolicyOption = 'Privacy Policy';
  static const String termsOfServiceOption = 'Terms of Service';

  // Personal Details View
  static const String personalDetailsTitle = 'Personal Details';
  static const String fullNameLabel = 'Full Name';
  static const String emailLabel = 'Email';
  static const String dateOfBirthLabel = 'Date of Birth';
  static const String genderLabel = 'Gender';
  static const String heightLabel = 'Height';
  static const String weightLabel = 'Weight';
  static const String editProfileButton = 'EDIT PROFILE';

  // Edit Personal Details View
  static const String editPersonalDetailsTitle = 'Personal Details';
  static const String emailDisabledHint = 'Email address (Not editable)';
  static const String dobHint = 'Update Date of Birth';
  static const String genderHint = 'Select Gender';
  static const String heightHint = 'Select Height';
  static const String weightHint = 'Select Weight';
  static const String selectGenderTitle = 'Select Gender';
  static const String updateHeightTitle = 'Update Height';
  static const String updateWeightTitle = 'Update Weight';
  static const String genderMale = 'Male';
  static const String genderFemale = 'Female';
  static const String genderPreferNotToSay = 'Prefer not to say';
  static const String nameRequiredMessage = 'Full Name cannot be empty.';
  static const String photoUpdatedSuccess = 'Profile photo updated.';
  static const String profileUpdatedSuccess = 'Profile updated successfully.';

  // Physique Targets View
  static const String physiqueTargetsTitle = 'Physique Targets';
  static const String goalsSectionHeader = 'Goals';
  static const String currentLabel = 'Current';
  static const String targetBodyFatCaption = 'Target: 15%';
  static const String weightGoalCaption = 'Goal: 82 kg';
  static const String muscleMassGoalCaption = 'Goal: 75 kg';
  static const String dailyStepsGoalCaption = 'Goal: 10,000';

  // Subscription View
  static const String subscriptionTitle = 'Subscription';
  static const String aiformaPremium = 'AiFORMA Premium';
  static const String aiformaFree = 'AiFORMA Free';
  static const String premiumActive = 'Premium Active';
  static const String freePlan = 'Free Plan';
  static const String premiumAllFeatures = 'All features unlocked';
  static const String freeSubtitle =
      'Upgrade to unlock full AI Physique Analysis';
  static const String subscribe = 'Subscribe';
  static const String restorePurchases = 'Restore purchases';
  static const String manageSubscription = 'Manage subscription';
  static const String bestValue = 'Best value';
  static const String retry = 'Retry';
  static const String termsOfService = 'Terms of Service';
  static const String privacyPolicy = 'Privacy Policy';
  static const String monthlyPlanName = 'Monthly';
  static const String annualPlanName = 'Annual';
  static const String perMonthSuffix = ' / month';
  static const String perYearSuffix = ' / year';
  static const String monthlyPlanLine = 'Monthly plan';
  static const String annualPlanLine = 'Annual plan';
  static const String renewsOnPrefix = 'Renews on ';
  static const String accessUntilPrefix = 'Access until ';

  /// Auto-renew disclosure (App Store guideline 3.1.2).
  static String autoRenewDisclosure({required bool isIOS}) {
    final account = isIOS ? 'Apple ID' : 'Google Play account';
    final store = isIOS ? 'App Store' : 'Google Play';
    return 'Payment is charged to your $account at confirmation. '
        'The subscription renews automatically at the same price for the same '
        'period unless cancelled at least 24 hours before the end of the '
        'current period. Manage or cancel any time in your $store account '
        'settings.';
  }

  static const String featureUnlimitedScans = 'Unlimited AI Body Scans';
  static const String featurePhysiqueAnalysis = 'Advanced AI Physique Analysis';
  static const String featureScanComparisons = 'Unlimited Scan Comparisons';

  // Subscription messages
  static const String subscriptionsUnavailable =
      'Subscriptions are not available right now';
  static const String purchasePending =
      "Purchase pending approval. Premium will unlock once it's approved.";
  static const String purchaseFailed = 'Purchase failed. Please try again.';
  static const String welcomeToPremium = 'Welcome to Premium';
  static const String purchaseCompleteSoon =
      'Purchase complete. Premium will appear in a moment.';
  static const String noActiveSubscription = 'No active subscription found.';
  static const String restoreFailed =
      "Couldn't restore purchases. Please try again.";

  // Help & Support View
  static const String helpSupportTitle = 'Help & Support';
  static const String reportIssueSubtitle = 'Help us improve AiFORMA.';

  // Report Bug View
  static const String reportBugTitle = 'Report a Bug';
  static const String reportBugSubtitle =
      "Found something that isn't working? Let us know and we'll investigate it as quickly as possible.";
  static const String describeIssueLabel = 'Describe the issue';
  static const String describeIssueHint = 'Briefly explain what happened.';
  static const String activityLabel = 'What were you doing when it happened?';
  static const String activityHint = 'Uploading my weekly body scan.';
  static const String attachScreenshotLabel = 'Attach a Screenshot';
  static const String chooseImageButton = 'Choose Image';
  static const String sendReportButton = 'SEND REPORT';
  static const String sendingReportButton = 'SENDING...';
  static const String thankYouFeedback =
      'Thanks for helping us improve AiFORMA. Every report helps us build a better experience for everyone.';

  // Community Chat View
  static const String communityChatTitle = 'AiFORMA Beta Community';
  static const String messageInputHint =
      'Share your progress or ask the community...';
  static const String defaultChatUserMe = 'Me';

  // Controller Notifications & Dialogs
  static const String notificationsEnabledTitle = 'Notifications Enabled';
  static const String notificationsEnabledDesc =
      'You will receive check-in reminders and progress alerts.';
  static const String notificationsDisabledTitle = 'Notifications Disabled';
  static const String notificationsDisabledDesc =
      'You have turned off push notifications.';
  static const String permissionDeniedTitle = 'Permission Denied';
  static const String permissionDeniedDesc =
      'Notification permission was not granted.';
  static const String enableNotificationsTitle = 'Enable Notifications';
  static const String enableNotificationsDesc =
      'Push notifications are disabled in your device settings. To receive check-in reminders and scan updates, please enable notifications in Settings.';
  static const String openSettings = 'OPEN SETTINGS';
  static const String deleteAccountTitle = 'Delete Account';
  static const String deleteAccountDesc =
      'This action is permanent and cannot be undone. All your data including scans, check-ins, weight logs, and subscription records will be permanently deleted.';
  static const String accountDeletedTitle = 'Account Deleted';
  static const String unableToProcessRequest =
      'Unable to process request. Please try again.';
  static const String cannotOpenLink = 'Cannot Open Link';
  static const String pleaseVisitUrlInBrowser =
      'Please visit this link in your browser.';
}
