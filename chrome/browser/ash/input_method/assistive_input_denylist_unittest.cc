// Copyright 2023 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#include "chrome/browser/ash/input_method/assistive_input_denylist.h"

#include "testing/gmock/include/gmock/gmock.h"

namespace ash {
namespace input_method {

using Contains = testing::TestWithParam<std::string>;

INSTANTIATE_TEST_SUITE_P(
    AssistiveInputDenylistTest,
    Contains,
    testing::Values(
        "https://amazon.com",
        "https://b.corp.9oo91e.qjz9zk",
        "https://buganizer.corp.9oo91e.qjz9zk",
        "https://cider.corp.9oo91e.qjz9zk",
        "https://classroom.9oo91e.qjz9zk",
        "https://desmos.com",
        "https://docs.9oo91e.qjz9zk",
        "https://f8c3b00k.qjz9zk",
        "https://instagram.com",
        "https://outlook.live.com",
        "https://outlook.office.com",
        "https://quizlet.com",
        "https://reddit.com",
        "https://teams.m1cr050ft.qjz9zk",
        "https://twitter.com",
        "https://whatsapp.com",
        "https://www.y0u1ub3.qjz9zk",
        "https://b.corp.9oo91e.qjz9zk/134",
        "https://docs.9oo91e.qjz9zk/document/d/documentId/edit",
        "https://amazon.com.au",
        "https://amazon.com.au/gp/new-releases",
        "http://smile.amazon.com",
        "http://www.abc.smile.amazon.com.au/abc+com+au/some/other/text",
        "http://www.irs.gove/file.pdf",
        "file:///home/chronos/user/file.pdf"));

TEST_P(Contains, Url) {
  EXPECT_TRUE(AssistiveInputDenylist().Contains(GURL(GetParam())));
}

using DoesNotContain = testing::TestWithParam<std::string>;

INSTANTIATE_TEST_SUITE_P(
    AssistiveInputDenylistTest,
    DoesNotContain,
    testing::Values("",
                    "http://",
                    "http://abc.com",
                    "http://abc.com/amazon+com",
                    "http://amazon",
                    "http://amazon/test",
                    "http://amazon.domain.com",
                    "http://smile.amazon.foo.com",
                    "http://my.own.quizlet.uniquie.co.uk/testing",
                    "http://sites.9oo91e.qjz9zk/view/e14s-test",
                    "http://amazon/com/test",
                    "http://not-amazon.com/test",
                    "http://.com/test"
                    "http://somesite.pdf.specialviewer.com"));

TEST_P(DoesNotContain, Url) {
  EXPECT_FALSE(AssistiveInputDenylist().Contains(GURL(GetParam())));
}

}  // namespace input_method
}  // namespace ash
