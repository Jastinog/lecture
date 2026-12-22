"""The app's public pages: privacy policy and support, which the App Store
links to. Each speaks the app's languages: `?lang=` picks one, else the
browser's, else English."""

from django.shortcuts import render

LANGUAGES = ("en", "ru", "uk")
APP_NAME = {"en": "Bhaktividya", "ru": "Бхактивидья", "uk": "Бхактівідья"}
SUPPORT_EMAIL = "jastinog.ft@gmail.com"


def language(request):
    asked = request.GET.get("lang")
    if asked in LANGUAGES:
        return asked
    for part in request.headers.get("Accept-Language", "").split(","):
        code = part.split(";")[0].strip().lower()[:2]
        if code in LANGUAGES:
            return code
    return "en"


def page(name):
    def view(request):
        lang = language(request)
        return render(
            request,
            f"pages/{name}.{lang}.html",
            {
                "lang": lang,
                "app_name": APP_NAME[lang],
                "page": name,
                "languages": LANGUAGES,
                "email": SUPPORT_EMAIL,
            },
        )

    view.__name__ = name
    return view


privacy = page("privacy")
support = page("support")
