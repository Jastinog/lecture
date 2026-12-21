from django.test import TestCase


class PageTests(TestCase):
    def test_pages_speak_the_asked_language(self):
        for path in ("/", "/privacy/", "/support/"):
            for lang, word in (("en", 'lang="en"'), ("ru", 'lang="ru"'), ("uk", 'lang="uk"')):
                response = self.client.get(f"{path}?lang={lang}")
                self.assertContains(response, word)

    def test_the_browser_language_is_the_default(self):
        response = self.client.get("/privacy/", HTTP_ACCEPT_LANGUAGE="uk-UA,uk;q=0.9,en;q=0.8")
        self.assertContains(response, "Політика конфіденційності")
        response = self.client.get("/privacy/", HTTP_ACCEPT_LANGUAGE="de-DE")
        self.assertContains(response, "Privacy Policy")
