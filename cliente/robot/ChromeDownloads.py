from selenium.webdriver.chrome.options import Options
from robot.api.deco import keyword


@keyword("Build Chrome Download Options")
def build_chrome_download_options(download_dir):
    options = Options()
    options.add_experimental_option(
        "prefs",
        {
            "download.default_directory": download_dir,
            "download.prompt_for_download": False,
            "profile.default_content_settings.popups": 0,
            "plugins.always_open_pdf_externally": True,
        },
    )
    return options
