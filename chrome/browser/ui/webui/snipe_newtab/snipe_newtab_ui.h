// Copyright 2026 Snipe Group Limited
// SnipeBrowser custom new-tab page (chrome://snipe-newtab).

#ifndef CHROME_BROWSER_UI_WEBUI_SNIPE_NEWTAB_SNIPE_NEWTAB_UI_H_
#define CHROME_BROWSER_UI_WEBUI_SNIPE_NEWTAB_SNIPE_NEWTAB_UI_H_

#include "chrome/browser/profiles/profile.h"
#include "chrome/common/webui_url_constants.h"
#include "chrome/grit/snipe_newtab_resources.h"
#include "chrome/grit/snipe_newtab_resources_map.h"
#include "content/public/browser/web_ui.h"
#include "content/public/browser/web_ui_controller.h"
#include "content/public/browser/web_ui_data_source.h"
#include "content/public/browser/webui_config.h"
#include "services/network/public/mojom/content_security_policy.mojom.h"
#include "ui/webui/webui_util.h"
#include "url/gurl.h"

class SnipeNewTabUI;

class SnipeNewTabUIConfig : public content::DefaultWebUIConfig<SnipeNewTabUI> {
 public:
  SnipeNewTabUIConfig()
      : DefaultWebUIConfig(content::kChromeUIScheme,
                           chrome::kChromeUISnipeNewTabHost) {}
};

class SnipeNewTabUI : public content::WebUIController {
 public:
  explicit SnipeNewTabUI(content::WebUI* web_ui)
      : content::WebUIController(web_ui) {
    Profile* profile = Profile::FromWebUI(web_ui);
    content::WebUIDataSource* source = content::WebUIDataSource::CreateAndAdd(
        profile, chrome::kChromeUISnipeNewTabHost);

    webui::SetupWebUIDataSource(source, kSnipeNewtabResources,
                                IDR_SNIPE_NEWTAB_INDEX_HTML);

    // Bundled splash uses inline script + fetch(tiles.json); no external deps.
    source->OverrideContentSecurityPolicy(
        network::mojom::CSPDirectiveName::ScriptSrc,
        "script-src 'self' 'unsafe-inline';");
    source->OverrideContentSecurityPolicy(
        network::mojom::CSPDirectiveName::StyleSrc,
        "style-src 'self' 'unsafe-inline';");
    source->OverrideContentSecurityPolicy(
        network::mojom::CSPDirectiveName::ImgSrc, "img-src 'self' data:;");
    source->OverrideContentSecurityPolicy(
        network::mojom::CSPDirectiveName::ConnectSrc, "connect-src 'none';");

    web_ui->OverrideTitle(u"New Tab");
  }

  SnipeNewTabUI(const SnipeNewTabUI&) = delete;
  SnipeNewTabUI& operator=(const SnipeNewTabUI&) = delete;

  static bool IsNewTabPageOrigin(const GURL& url) {
    return url.DeprecatedGetOriginAsURL() ==
           GURL(chrome::kChromeUISnipeNewTabURL).DeprecatedGetOriginAsURL();
  }
};

#endif  // CHROME_BROWSER_UI_WEBUI_SNIPE_NEWTAB_SNIPE_NEWTAB_UI_H_
