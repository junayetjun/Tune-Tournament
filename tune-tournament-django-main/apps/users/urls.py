from django.urls import path
from rest_framework_simplejwt.views import (
    TokenObtainPairView,
    TokenRefreshView,
)
from .views import (
    RegisterView, ProfileView, LogoutView, SoftDeleteUserView, 
    SocialLoginView, SocialAuthSuccessView, SocialAuthPollView,
    VerifyRegistrationOTPView, ForgotPasswordView, 
    VerifyForgotPasswordOTPView, ResetPasswordView
)

urlpatterns = [
    path('register/', RegisterView.as_view(), name='auth_register'),
    path('register/verify-otp/', VerifyRegistrationOTPView.as_view(), name='auth_register_verify_otp'),
    path('forgot-password/', ForgotPasswordView.as_view(), name='auth_forgot_password'),
    path('forgot-password/verify-otp/', VerifyForgotPasswordOTPView.as_view(), name='auth_verify_forgot_password_otp'),
    path('reset-password/', ResetPasswordView.as_view(), name='auth_reset_password'),
    path('login/', TokenObtainPairView.as_view(), name='token_obtain_pair'),
    path('social-login/', SocialLoginView.as_view(), name='social_login'),
    path('login/refresh/', TokenRefreshView.as_view(), name='token_refresh'),
    path('logout/', LogoutView.as_view(), name='auth_logout'),
    path('profile/', ProfileView.as_view(), name='user_profile'),
    path('account/delete/', SoftDeleteUserView.as_view(), name='user_delete'),
    path('social-login/success/', SocialAuthSuccessView.as_view(), name='social_login_success'),
    path('social-login/poll/', SocialAuthPollView.as_view(), name='social_login_poll'),
]
