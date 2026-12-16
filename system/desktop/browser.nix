_: {
  # Lets browsers open USB serial ports (/dev/ttyACM*) for Web Serial flashers
  # such as ESP Web Tools.
  users.users.emmberkat.extraGroups = [ "dialout" ];

  home-manager.users.emmberkat.programs = {
    firefox = {
      enable = true;
      policies = {
        DisableTelemetry = true;
        DisableFirefoxStudies = true;
        DisablePocket = true;
        FirefoxHome = {
          SponsoredTopSites = false;
          SponsoredStories = false;
          SponsoredPocket = false;
          Stories = false;
        };
        FirefoxSuggest.SponsoredSuggestions = false;
        UserMessaging = {
          ExtensionRecommendations = false;
          FeatureRecommendations = false;
          MoreFromMozilla = false;
          SkipOnboarding = true;
          UrlbarInterventions = false;
        };
        OverridePostUpdatePage = "";
        ExtensionSettings = {
          "*".installation_mode = "blocked";
          "uBlock0@raymondhill.net" = {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi";
            installation_mode = "force_installed";
          };
          "{446900e4-71c2-419f-a6a7-df9c091e268b}" = {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/bitwarden-password-manager/latest.xpi";
            installation_mode = "force_installed";
          };
          "{a6c4a591-f1b2-4f03-b3ff-767e5bedf4e7}" = {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/user-agent-string-switcher/latest.xpi";
            installation_mode = "force_installed";
          };
          "firefox@tampermonkey.net" = {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/tampermonkey/latest.xpi";
            installation_mode = "force_installed";
          };
        };
      };
      profiles.default = {
        bookmarks = {
          force = true;
          settings = [
            {
              toolbar = true;
              bookmarks = [
                {
                  name = "Nix Search";
                  url = "https://search.nixos.org";
                }
              ];
            }
          ];
        };
        settings = {
          "browser.newtabpage.activity-stream.showSponsoredTopSites" = false;
          "browser.newtabpage.activity-stream.trendingSearch.enabled" = false;
          "browser.newtabpage.activity-stream.feeds.trendingsearchfeed" = false;
        };
      };
    };
  };
}
