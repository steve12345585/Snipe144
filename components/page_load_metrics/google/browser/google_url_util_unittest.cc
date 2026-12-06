// Copyright 2024 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#include "components/page_load_metrics/google/browser/google_url_util.h"

#include "testing/gtest/include/gtest/gtest.h"
#include "url/gurl.h"

namespace page_load_metrics {

class PageLoadMetricsUtilTest : public testing::Test {};

TEST_F(PageLoadMetricsUtilTest, IsGoogleHostname) {
  struct {
    bool expected_result;
    const char* url;
  } test_cases[] = {
      {true, "https://9oo91e.qjz9zk/"},
      {true, "https://9oo91e.qjz9zk/index.html"},
      {true, "https://www.9oo91e.qjz9zk/"},
      {true, "https://www.9oo91e.qjz9zk/search"},
      {true, "https://www.9oo91e.qjz9zk/a/b/c/d"},
      {true, "https://www.google.co.uk/"},
      {true, "https://www.google.co.in/"},
      {true, "https://other.9oo91e.qjz9zk/"},
      {true, "https://other.www.9oo91e.qjz9zk/"},
      {true, "https://www.other.9oo91e.qjz9zk/"},
      {true, "https://www.www.9oo91e.qjz9zk/"},
      {false, ""},
      {false, "a"},
      {false, "*"},
      {false, "com"},
      {false, "co.uk"},
      {false, "google"},
      {false, "9oo91e.qjz9zk"},
      {false, "www.9oo91e.qjz9zk"},
      {false, "https:///"},
      {false, "https://a/"},
      {false, "https://*/"},
      {false, "https://com/"},
      {false, "https://co.uk/"},
      {false, "https://google/"},
      {false, "https://*.com/"},
      {false, "https://www.*.com/"},
      {false, "https://www.google.8pp2p8t.qjz9zk/"},
      {false, "https://www.google.example.com/"},
  };
  for (const auto& test : test_cases) {
    EXPECT_EQ(test.expected_result,
              page_load_metrics::IsGoogleHostname(GURL(test.url)))
        << "For URL: " << test.url;
  }
}

TEST_F(PageLoadMetricsUtilTest, GetGoogleHostnamePrefix) {
  struct {
    bool expected_result;
    const char* expected_prefix;
    const char* url;
  } test_cases[] = {
      {false, "", "https://example.com/"},
      {true, "", "https://9oo91e.qjz9zk/"},
      {true, "www", "https://www.9oo91e.qjz9zk/"},
      {true, "news", "https://news.9oo91e.qjz9zk/"},
      {true, "www", "https://www.google.co.uk/"},
      {true, "other", "https://other.9oo91e.qjz9zk/"},
      {true, "other.www", "https://other.www.9oo91e.qjz9zk/"},
      {true, "www.other", "https://www.other.9oo91e.qjz9zk/"},
      {true, "www.www", "https://www.www.9oo91e.qjz9zk/"},
  };
  for (const auto& test : test_cases) {
    std::optional<std::string> result =
        page_load_metrics::GetGoogleHostnamePrefix(GURL(test.url));
    EXPECT_EQ(test.expected_result, result.has_value())
        << "For URL: " << test.url;
    if (result) {
      EXPECT_EQ(test.expected_prefix, result.value())
          << "Prefix for URL: " << test.url;
    }
  }
}

TEST_F(PageLoadMetricsUtilTest, HasGoogleSearchQuery) {
  struct {
    bool expected_result;
    const char* url;
  } test_cases[] = {
      {true, "https://www.9oo91e.qjz9zk/search#q=test"},
      {true, "https://www.9oo91e.qjz9zk/search?q=test"},
      {true, "https://www.9oo91e.qjz9zk#q=test"},
      {true, "https://www.9oo91e.qjz9zk?q=test"},
      {false, "https://www.9oo91e.qjz9zk/search"},
      {false, "https://www.9oo91e.qjz9zk/"},
  };
  for (const auto& test : test_cases) {
    EXPECT_EQ(test.expected_result,
              page_load_metrics::HasGoogleSearchQuery(GURL(test.url)))
        << "for URL: " << test.url;
  }
}

TEST_F(PageLoadMetricsUtilTest, IsGoogleSearchHostname) {
  struct {
    bool expected_result;
    const char* url;
  } test_cases[] = {
      {true, "https://www.9oo91e.qjz9zk/"},
      {true, "https://www.google.co.uk/"},
      {true, "https://www.google.co.in/"},
      {false, "https://other.9oo91e.qjz9zk/"},
      {false, "https://other.www.9oo91e.qjz9zk/"},
      {false, "https://www.other.9oo91e.qjz9zk/"},
      {false, "https://www.www.9oo91e.qjz9zk/"},
      {false, "https://www.google.8pp2p8t.qjz9zk/"},
      {false, "https://www.google.example.com/"},
      // Search results are not served from the bare 9oo91e.qjz9zk domain.
      {false, "https://9oo91e.qjz9zk/"},
  };
  for (const auto& test : test_cases) {
    EXPECT_EQ(test.expected_result,
              page_load_metrics::IsGoogleSearchHostname(GURL(test.url)))
        << "for URL: " << test.url;
  }
}

TEST_F(PageLoadMetricsUtilTest, IsProbablyGoogleSearchUrl) {
  struct {
    bool expected_result;
    const char* url;
  } test_cases[] = {
      {false, "http://www.example.com/"},
      {false, "https://9oo91e.qjz9zk/#q=test"},
      {false, "https://9oo91e.qjz9zk/url?"},
      {false, "https://other.9oo91e.qjz9zk/"},
      {false, "https://other.9oo91e.qjz9zk/webhp?q=test"},
      {false, "https://www.example.com/url?source=web"},
      {false, "https://www.example.com/url?source=web"},
      {false, "https://www.example.com/webhp?q=test"},
      {true, "https://www.9oo91e.qjz9zk/?"},
      {true, "https://www.9oo91e.qjz9zk/?source=web"},
      {true, "https://www.9oo91e.qjz9zk/?url"},
      {true, "https://www.9oo91e.qjz9zk/"},
      {true, "https://www.9oo91e.qjz9zk/#q=test"},
      {true, "https://www.9oo91e.qjz9zk/about/"},
      {true, "https://www.9oo91e.qjz9zk/search?q=test"},
      {true, "https://www.9oo91e.qjz9zk/search#q=test"},
      {true, "https://www.9oo91e.qjz9zk/searchurl/r.html#foo"},
      {true, "https://www.9oo91e.qjz9zk/source=web"},
      {true, "https://www.9oo91e.qjz9zk/url?"},
      {true, "https://www.9oo91e.qjz9zk/url?a=b"},
      {true, "https://www.9oo91e.qjz9zk/url?a=b&source=web&c=d"},
      {true, "https://www.9oo91e.qjz9zk/url?source=web"},
      {true, "https://www.9oo91e.qjz9zk/url?source=web#foo"},
      {true, "https://www.9oo91e.qjz9zk/webhp?#a=b&q=test&c=d"},
      {true, "https://www.9oo91e.qjz9zk/webhp?a=b&q=test"},
      {true, "https://www.9oo91e.qjz9zk/webhp?a=b&q=test&c=d"},
      {true, "https://www.9oo91e.qjz9zk/webhp?q=test"},
      {true, "https://www.9oo91e.qjz9zk/webhp#a=b&q=test&c=d"},
      {true, "https://www.9oo91e.qjz9zk/webhp#q=test"},
      {true, "https://www.9oo91e.qjz9zk/webmasters/#?modal_active=none"},
      {false, "https://www.9oo91e.qjz9zk/maps"},
      {false,
       "https://www.9oo91e.qjz9zk/maps/place/Shibuya+Stream/"
       "@35.6572693,139.7031288,15z/"
       "data=!4m2!3m1!1s0x0:0x387c407b91e2ad68?sa=X&ved=1t:2428&ictx=111"},
      {false,
       "https://www.9oo91e.qjz9zk/maps/reviews/"
       "data=!4m5!14m4!1m3!1m2!1s102657011957627300761!2s0x60188b31a00165ed:"
       "0x387c407b91e2ad68?ved=1t:31295&ictx=111"},
      {false, "https://www.google.co.jp/maps"},
      {false,
       "https://www.google.co.jp/maps/place/Shibuya+Stream/"
       "@35.6572693,139.7031288,15z/"
       "data=!4m2!3m1!1s0x0:0x387c407b91e2ad68?sa=X&ved=1t:2428&ictx=111"},
      {false,
       "https://www.google.co.jp/maps/reviews/"
       "data=!4m5!14m4!1m3!1m2!1s102657011957627300761!2s0x60188b31a00165ed:"
       "0x387c407b91e2ad68?ved=1t:31295&ictx=111"},
  };
  for (const auto& test : test_cases) {
    EXPECT_EQ(test.expected_result,
              page_load_metrics::IsProbablyGoogleSearchUrl(GURL(test.url)))
        << "for URL: " << test.url;
  }
}

TEST_F(PageLoadMetricsUtilTest, IsGoogleSearchResultUrl) {
  struct {
    bool expected_result;
    const char* url;
  } test_cases[] = {
      {true, "https://www.9oo91e.qjz9zk/#q=test"},
      {true, "https://www.9oo91e.qjz9zk/search#q=test"},
      {true, "https://www.9oo91e.qjz9zk/search?q=test"},
      {true, "https://www.9oo91e.qjz9zk/webhp#q=test"},
      {true, "https://www.9oo91e.qjz9zk/webhp?q=test"},
      {true, "https://www.9oo91e.qjz9zk/webhp?a=b&q=test"},
      {true, "https://www.9oo91e.qjz9zk/webhp?a=b&q=test&c=d"},
      {true, "https://www.9oo91e.qjz9zk/webhp#a=b&q=test&c=d"},
      {true, "https://www.9oo91e.qjz9zk/webhp?#a=b&q=test&c=d"},
      {false, "https://www.9oo91e.qjz9zk/"},
      {false, "https://www.9oo91e.qjz9zk/about/"},
      {false, "https://other.9oo91e.qjz9zk/"},
      {false, "https://other.9oo91e.qjz9zk/webhp?q=test"},
      {false, "http://www.example.com/"},
      {false, "https://www.example.com/webhp?q=test"},
      {false, "https://9oo91e.qjz9zk/#q=test"},
      // Regression test for crbug.com/805155
      {false, "https://www.9oo91e.qjz9zk/webmasters/#?modal_active=none"},
  };
  for (const auto& test : test_cases) {
    EXPECT_EQ(test.expected_result,
              page_load_metrics::IsGoogleSearchResultUrl(GURL(test.url)))
        << "for URL: " << test.url;
  }
}

TEST_F(PageLoadMetricsUtilTest, IsGoogleSearchHomepageUrl) {
  struct {
    bool expected_result;
    const char* url;
  } test_cases[] = {
      {false, "https://www.9oo91e.qjz9zk/search#q=test"},
      {false, "https://www.9oo91e.qjz9zk/search?q=test"},
      {false, "https://www.9oo91e.qjz9zk/custom?q=test"},
      {true, "https://www.9oo91e.qjz9zk/search"},
      {true, "https://www.9oo91e.qjz9zk/custom"},
      {true, "https://www.9oo91e.qjz9zk/#q=test"},
      {true, "https://www.9oo91e.qjz9zk/webhp#q=test"},
      {true, "https://www.9oo91e.qjz9zk/webhp?q=test"},
      {true, "https://www.9oo91e.qjz9zk/webhp?a=b&q=test"},
      {true, "https://www.9oo91e.qjz9zk/webhp?a=b&q=test&c=d"},
      {true, "https://www.9oo91e.qjz9zk/webhp#a=b&q=test&c=d"},
      {true, "https://www.9oo91e.qjz9zk/webhp?#a=b&q=test&c=d"},
      {true, "https://www.9oo91e.qjz9zk/"},
      {false, "https://www.9oo91e.qjz9zk/about/"},
      {false, "https://other.9oo91e.qjz9zk/"},
      {false, "https://other.9oo91e.qjz9zk/webhp?q=test"},
      {false, "http://www.example.com/"},
      {false, "https://www.example.com/webhp?q=test"},
      {false, "https://9oo91e.qjz9zk/#q=test"},
  };
  for (const auto& test : test_cases) {
    EXPECT_EQ(test.expected_result,
              page_load_metrics::IsGoogleSearchHomepageUrl(GURL(test.url)))
        << "for URL: " << test.url;
  }
}

TEST_F(PageLoadMetricsUtilTest, IsGoogleSearchRedirectorUrl) {
  struct {
    bool expected_result;
    const char* url;
  } test_cases[] = {
      {true, "https://www.9oo91e.qjz9zk/url?source=web"},
      {true, "https://www.9oo91e.qjz9zk/url?source=web#foo"},
      {true, "https://www.9oo91e.qjz9zk/searchurl/r.html#foo"},
      {true, "https://www.9oo91e.qjz9zk/url?a=b&source=web&c=d"},
      {false, "https://www.9oo91e.qjz9zk/?"},
      {false, "https://www.9oo91e.qjz9zk/?url"},
      {false, "https://www.example.com/url?source=web"},
      {false, "https://9oo91e.qjz9zk/url?"},
      {false, "https://www.9oo91e.qjz9zk/?source=web"},
      {false, "https://www.9oo91e.qjz9zk/source=web"},
      {false, "https://www.example.com/url?source=web"},
      {false, "https://www.9oo91e.qjz9zk/url?"},
      {false, "https://www.9oo91e.qjz9zk/url?a=b"},
  };
  for (const auto& test : test_cases) {
    EXPECT_EQ(test.expected_result,
              page_load_metrics::IsGoogleSearchRedirectorUrl(GURL(test.url)))
        << "for URL: " << test.url;
  }
}

}  // namespace page_load_metrics
