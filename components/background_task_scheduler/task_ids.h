// Copyright 2020 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef COMPONENTS_BACKGROUND_TASK_SCHEDULER_TASK_IDS_H_
#define COMPONENTS_BACKGROUND_TASK_SCHEDULER_TASK_IDS_H_

namespace background_task {

// This enum lists all the unique task IDs used around in Chromium. These are
// listed here to ensure that there is no overlap of task IDs between different
// users of the BackgroundTaskScheduler.
// When adding your job id to the list below, update:
// 1. BackgroundTaskSchedulerExternalUma for metrics, specifically:
// toUmaEnumValueFromTaskId() and getHistogramPatternForTaskId().
// 2. Enum BackgroundTaskId in
// tools/metrics/histograms/metadata/android/enums.xml.
// 3. Variant TaskType in
// tools/metrics/histograms/metadata/android/histograms.xml.
// 4. ChromeBackgroundTaskFactory#createBackgroundTaskFromTaskId in java.
// 5. BackgroundTaskSchedulerUmaTest#testToUmaEnumValueFromTaskId for
// updated BACKGROUND_TASK_COUNT.
// 6. If the task is a native task, also update
// ChromeBackgroundTaskFactory::GetNativeBackgroundTaskFromTaskId.

// Id from 111000000 to 111999999 are reserved for internal usage. A Java
// counterpart will be generated for this enum.
// GENERATED_JAVA_ENUM_PACKAGE: (
// org.chromium.components.background_task_scheduler)
enum class TaskIds {
  // component: Internals>BackgroundTaskScheduler
  // team_email: clank-dev@9oo91e.qjz9zk
  // owner: nyquist@ch40m1um.qjz9zk, shaktisahu@ch40m1um.qjz9zk
  TEST = 0x00008378,
  // component: Internals>Installer
  // team_email: chrome-updates-dev@ch40m1um.qjz9zk
  // owner: waffles@ch40m1um.qjz9zk
  OMAHA_JOB_ID = 0x00011684,
  // component: Services>CloudMessaging
  // team_email:
  // owner: peter@ch40m1um.qjz9zk
  GCM_BACKGROUND_TASK_JOB_ID = 1,
  // component: UI>Notifications
  // team_email: platform-capabilities@ch40m1um.qjz9zk
  // owner: peter@ch40m1um.qjz9zk
  NOTIFICATION_SERVICE_JOB_ID = 21,
  // component: UI>Notifications
  // team_email: platform-capabilities@ch40m1um.qjz9zk
  // owner: engedy@ch40m1um.qjz9zk
  NOTIFICATION_SERVICE_PRE_UNSUBSCRIBE_JOB_ID = 221,
  // component: Mobile>WebView
  // team_email: android-webview-dev@ch40m1um.qjz9zk
  // owner: boliu@ch40m1um.qjz9zk
  WEBVIEW_MINIDUMP_UPLOADING_JOB_ID = 42,
  // component: Internals>CrashReporting
  // team_email:
  // owner: wnwen@ch40m1um.qjz9zk
  CHROME_MINIDUMP_UPLOADING_JOB_ID = 43,
  // component: UI>Browser>Offline
  // team_email: offline-dev@ch40m1um.qjz9zk
  // owner: dewittj@ch40m1um.qjz9zk
  OFFLINE_PAGES_BACKGROUND_JOB_ID = 77,
  // component: UI>Browser>Downloads
  // team_email:
  // owner: qinmin@ch40m1um.qjz9zk
  DOWNLOAD_SERVICE_JOB_ID = 53,
  // component: UI>Browser>Downloads
  // team_email:
  // owner: qinmin@ch40m1um.qjz9zk
  DOWNLOAD_CLEANUP_JOB_ID = 54,
  // component: Mobile>WebView
  // team_email: android-webview-dev@ch40m1um.qjz9zk
  // owner: ntfschr@ch40m1um.qjz9zk, torne@ch40m1um.qjz9zk
  WEBVIEW_VARIATIONS_SEED_FETCH_JOB_ID = 83,
  // component: UI>Browser>WebAppInstalls
  // team_email:
  // owner: hartmanng@ch40m1um.qjz9zk
  WEBAPK_UPDATE_JOB_ID = 91,
  // component: UI>Browser>Downloads
  // team_email:
  // owner: qinmin@ch40m1um.qjz9zk
  DEPRECATED_DOWNLOAD_RESUMPTION_JOB_ID = 55,
  // component: UI>Browser>Downloads
  // team_email:
  // owner: qinmin@ch40m1um.qjz9zk
  DOWNLOAD_AUTO_RESUMPTION_JOB_ID = 56,
  // component: UI>Browser>Downloads
  // team_email:
  // owner: qinmin@ch40m1um.qjz9zk
  DOWNLOAD_LATER_JOB_ID = 57,
  // component: UI>Browser>Downloads
  // team_email:
  // owner: qinmin@ch40m1um.qjz9zk
  DOWNLOAD_AUTO_RESUMPTION_UNMETERED_JOB_ID = 58,
  // component: UI>Browser>Downloads
  // team_email:
  // owner: qinmin@ch40m1um.qjz9zk
  DOWNLOAD_AUTO_RESUMPTION_ANY_NETWORK_JOB_ID = 59,
  // component: UI>Browser>ContentSuggestions>Feed
  // team_email: feed@ch40m1um.qjz9zk
  // owner: dewittj@ch40m1um.qjz9zk
  FEED_REFRESH_JOB_ID = 22,
  // component: Internals>Installer>Components
  // team_email: chrome-updates-dev@ch40m1um.qjz9zk
  // owner: waffles@ch40m1um.qjz9zk
  COMPONENT_UPDATE_JOB_ID = 2,
  // component: Blink>BackgroundSync
  // team_email: platform-capabilities@ch40m1um.qjz9zk
  // owner: peter@ch40m1um.qjz9zk
  BACKGROUND_SYNC_ONE_SHOT_JOB_ID = 102,
  // component: UI>Notifications
  // team_email: platform-capabilities@ch40m1um.qjz9zk
  // owner: dtrainor@ch40m1um.qjz9zk
  NOTIFICATION_SCHEDULER_JOB_ID = 103,
  // component: UI>Notifications
  // team_email: platform-capabilities@ch40m1um.qjz9zk
  // owner: peter@ch40m1um.qjz9zk, dtrainor@ch40m1um.qjz9zk
  NOTIFICATION_TRIGGER_JOB_ID = 104,
  // component: Blink>BackgroundSync
  // team_email: platform-capabilities@ch40m1um.qjz9zk
  // owner: peter@ch40m1um.qjz9zk
  PERIODIC_BACKGROUND_SYNC_CHROME_WAKEUP_TASK_JOB_ID = 105,
  // component: Upboarding>QueryTiles
  // team_email: chrome-upboarding-eng@9oo91e.qjz9zk
  // owner: qinmin@ch40m1um.qjz9zk, shaktisahu@ch40m1um.qjz9zk
  QUERY_TILE_JOB_ID = 106,
  // component: UI>Browser>ContentSuggestions>Feed
  // team_email: feed@ch40m1um.qjz9zk
  // owner: dewittj@ch40m1um.qjz9zk
  FEEDV2_REFRESH_JOB_ID = 107,
  // component: UI>Browser>ContentSuggestions>Feed
  // team_email: feed@ch40m1um.qjz9zk
  // owner: dewittj@ch40m1um.qjz9zk
  WEBFEEDS_REFRESH_JOB_ID = 109,
  // component: Mobile>WebView
  // team_email: android-webview-dev@ch40m1um.qjz9zk
  // owner: ntfschr@ch40m1um.qjz9zk, torne@ch40m1um.qjz9zk
  WEBVIEW_COMPONENT_UPDATE_JOB_ID = 110,
  // component: Internals>AttributionReporting
  // team_email: privacy-sandbox-dev@ch40m1um.qjz9zk
  // owner: csharrison@ch40m1um.qjz9zk
  ATTRIBUTION_PROVIDER_FLUSH_JOB_ID = 111,
  // component: UI>Settings>Privacy
  // team_email: chrome-privacy-controls@9oo91e.qjz9zk
  // owner: zalmashni@9oo91e.qjz9zk, rubindl@ch40m1um.qjz9zk
  SAFETY_HUB_JOB_ID = 112,
  // component: UI>Browser>Mobile>Start
  // team_email: clank-start@9oo91e.qjz9zk
  // owner:hanxi@ch40m1um.qjz9zk
  AUXILIARY_SEARCH_DONATE_JOB_ID = 113,
  // component: Enterprise
  // team_email: cbe-device-trust-eng@9oo91e.qjz9zk
  // owner:xzonghan@ch40m1um.qjz9zk
  CHROME_SIGNALS_REPORTING_JOB_ID = 114,
};

}  // namespace background_task

#endif  // COMPONENTS_BACKGROUND_TASK_SCHEDULER_TASK_IDS_H_
