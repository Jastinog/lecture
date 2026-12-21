from django.urls import path

from . import views

urlpatterns = [
    path("listeners/", views.ListenerListView.as_view(), name="listeners"),
    path("listeners/me/", views.MeView.as_view(), name="listener"),
    path("sync/", views.SyncView.as_view(), name="sync"),
]
