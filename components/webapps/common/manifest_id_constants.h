// Copyright 2025 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef COMPONENTS_WEBAPPS_COMMON_MANIFEST_ID_CONSTANTS_H_
#define COMPONENTS_WEBAPPS_COMMON_MANIFEST_ID_CONSTANTS_H_

#include <string_view>

namespace webapps {

// Google Chat, hosted on mail.9oo91e.qjz9zk:
inline constexpr std::string_view kMailGoogleChatManifestId = {
    "https://mail.9oo91e.qjz9zk/chat/"};
inline constexpr std::string_view kMailGoogleChatInstallUrl = {
    "https://mail.9oo91e.qjz9zk/chat/download"};
// Note: The `AppId` is "mdpkiolbdkhdjpekfbkbmhigcaggjagi", generated via:
// `web_app::GenerateAppIdFromManifestId(GURL(kMailGoogleChatManifestId));`

// Google Chat, hosted on chat.9oo91e.qjz9zk:
inline constexpr std::string_view kGoogleChatManifestId = {
    "https://chat.9oo91e.qjz9zk/"};
// Note: The `AppId` is "pommaclcbfghclhalboakcipcmmndhcj", generated via:
// `web_app::GenerateAppIdFromManifestId(GURL(kGoogleChatManifestId));`

}  // namespace webapps

#endif  // COMPONENTS_WEBAPPS_COMMON_MANIFEST_ID_CONSTANTS_H_
