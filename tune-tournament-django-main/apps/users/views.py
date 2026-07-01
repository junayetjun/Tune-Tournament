from rest_framework import generics, status, permissions
from rest_framework.response import Response
from rest_framework.views import APIView
from django.contrib.auth import get_user_model
from rest_framework_simplejwt.tokens import RefreshToken
from .serializers import UserSerializer, RegisterSerializer, ProfileUpdateSerializer, VerifyOTPSerializer, ForgotPasswordSerializer, ResetPasswordSerializer
from .email_utils import send_registration_otp, send_forgot_password_otp

User = get_user_model()

class RegisterView(generics.CreateAPIView):
    queryset = User.objects.all()
    permission_classes = (permissions.AllowAny,)
    serializer_class = RegisterSerializer

    def create(self, request, *args, **kwargs):
        from .models import OTPVerification

        email = request.data.get('email', '').strip().lower()

        # Check if an account already exists with this email
        existing_user = User.objects.filter(email__iexact=email).first()
        if existing_user:
            if existing_user.is_active:
                # Fully verified account — reject
                return Response(
                    {'error': 'An account with this email already exists. Please log in.'},
                    status=status.HTTP_400_BAD_REQUEST
                )
            else:
                # Account exists but not verified — resend a fresh OTP
                otp = OTPVerification.objects.create(user=existing_user, purpose='registration')
                send_registration_otp(
                    to_email=existing_user.email,
                    otp=otp.otp_code,
                    first_name=existing_user.first_name,
                )
                return Response(
                    {'detail': 'A new OTP has been sent to your email. Please verify your account.'},
                    status=status.HTTP_200_OK
                )

        # New user — proceed with normal registration
        return super().create(request, *args, **kwargs)

    def perform_create(self, serializer):
        from .models import OTPVerification
        user = serializer.save()
        otp = OTPVerification.objects.create(user=user, purpose='registration')
        send_registration_otp(
            to_email=user.email,
            otp=otp.otp_code,
            first_name=user.first_name,
        )

class ProfileView(generics.RetrieveUpdateAPIView):
    queryset = User.objects.all()
    permission_classes = (permissions.IsAuthenticated,)
    serializer_class = UserSerializer

    def get_object(self):
        return self.request.user

    def get_serializer_class(self):
        if self.request.method in ['PUT', 'PATCH']:
            return ProfileUpdateSerializer
        return UserSerializer

class LogoutView(APIView):
    permission_classes = (permissions.IsAuthenticated,)

    def post(self, request):
        try:
            refresh_token = request.data["refresh"]
            token = RefreshToken(refresh_token)
            token.blacklist()
            return Response(status=status.HTTP_205_RESET_CONTENT)
        except Exception as e:
            return Response(status=status.HTTP_400_BAD_REQUEST)

class SoftDeleteUserView(APIView):
    permission_classes = (permissions.IsAuthenticated,)

    def delete(self, request):
        user = request.user
        user.soft_delete()
        return Response(status=status.HTTP_204_NO_CONTENT)

from .serializers import SocialLoginSerializer
from social_django.utils import load_strategy, load_backend
from social_core.exceptions import MissingBackend, AuthTokenError, AuthForbidden
from rest_framework_simplejwt.tokens import RefreshToken

class SocialLoginView(generics.GenericAPIView):
    serializer_class = SocialLoginSerializer
    permission_classes = (permissions.AllowAny,)

    def post(self, request):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        
        provider = serializer.validated_data['provider']
        access_token = serializer.validated_data['access_token']
        email = serializer.validated_data.get('email')
        
        strategy = load_strategy(request)
        
        try:
            backend = load_backend(strategy=strategy, name=provider, redirect_uri=None)
        except MissingBackend:
            return Response({'error': 'Invalid provider'}, status=status.HTTP_400_BAD_REQUEST)
            
        try:
            user = backend.do_auth(access_token)
        except (AuthTokenError, AuthForbidden) as e:
            print(f"Social Auth Token Error: {e}")
            return Response({'error': f'Invalid token: {str(e)}'}, status=status.HTTP_400_BAD_REQUEST)
        except Exception as e:
            import traceback
            traceback.print_exc()
            return Response({'error': f'Authentication failed: {str(e)}'}, status=status.HTTP_400_BAD_REQUEST)
            
        if not user:
            return Response({'error': 'Authentication failed: Provider did not return a user'}, status=status.HTTP_400_BAD_REQUEST)

        if not user.is_active:
            return Response({'error': 'User account is disabled'}, status=status.HTTP_403_FORBIDDEN)

        refresh = RefreshToken.for_user(user)
        
        return Response({
            'refresh': str(refresh),
            'access': str(refresh.access_token),
            'user': UserSerializer(user).data
        })

from django.core.cache import cache
from django.http import HttpResponse

class SocialAuthSuccessView(APIView):
    permission_classes = (permissions.IsAuthenticated,)
    
    def get(self, request):
        socket_id = request.GET.get('socket_id')
        if not socket_id:
            return HttpResponse("Missing socket_id", status=400)
            
        user = request.user
        refresh = RefreshToken.for_user(user)
        
        token_data = {
            'refresh': str(refresh),
            'access': str(refresh.access_token),
            'user': UserSerializer(user).data
        }
        
        # Store in cache for 5 minutes
        cache.set(f"social_auth_{socket_id}", token_data, timeout=300)
        
        return HttpResponse("""
            <html>
            <head>
                <title>Login Successful</title>
                <style>
                    body {
                        background-color: #121212;
                        color: white;
                        font-family: sans-serif;
                        display: flex;
                        flex-direction: column;
                        align-items: center;
                        justify-content: center;
                        height: 100vh;
                        margin: 0;
                    }
                    .success-icon {
                        font-size: 64px;
                        color: #4CAF50;
                        margin-bottom: 20px;
                    }
                </style>
            </head>
            <body>
                <div class="success-icon">✓</div>
                <h1>Login Successful</h1>
                <p>You can close this window now.</p>
                <script>
                    setTimeout(function() {
                        window.close();
                    }, 2000);
                </script>
            </body>
            </html>
        """)

class SocialAuthPollView(APIView):
    permission_classes = (permissions.AllowAny,)
    
    def get(self, request):
        socket_id = request.GET.get('socket_id')
        if not socket_id:
            return Response({'error': 'Missing socket_id'}, status=status.HTTP_400_BAD_REQUEST)
            
        data = cache.get(f"social_auth_{socket_id}")
        if data:
            cache.delete(f"social_auth_{socket_id}")
            return Response(data)
        
        return Response({'status': 'pending'}, status=status.HTTP_202_ACCEPTED)

class VerifyRegistrationOTPView(APIView):
    permission_classes = (permissions.AllowAny,)

    def post(self, request):
        serializer = VerifyOTPSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data['email']
        otp_code = serializer.validated_data['otp_code']

        try:
            user = User.objects.get(email=email)
        except User.DoesNotExist:
            return Response({'error': 'User not found'}, status=status.HTTP_404_NOT_FOUND)

        from .models import OTPVerification
        otp = OTPVerification.objects.filter(user=user, purpose='registration').order_by('-created_at').first()
        
        if not otp or otp.otp_code != otp_code:
            return Response({'error': 'Invalid OTP'}, status=status.HTTP_400_BAD_REQUEST)
        
        if not otp.is_valid():
            return Response({'error': 'OTP expired'}, status=status.HTTP_400_BAD_REQUEST)

        otp.is_verified = True
        otp.save()

        user.is_active = True
        user.save()

        refresh = RefreshToken.for_user(user)
        return Response({
            'refresh': str(refresh),
            'access': str(refresh.access_token),
            'user': UserSerializer(user).data
        })

class ForgotPasswordView(APIView):
    permission_classes = (permissions.AllowAny,)

    def post(self, request):
        serializer = ForgotPasswordSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data['email']

        try:
            user = User.objects.get(email=email, is_active=True)
        except User.DoesNotExist:
            return Response(
                {'error': 'No active account found with this email address.'},
                status=status.HTTP_404_NOT_FOUND
            )

        from .models import OTPVerification
        otp = OTPVerification.objects.create(user=user, purpose='forgot_password')
        send_forgot_password_otp(
            to_email=user.email,
            otp=otp.otp_code,
            first_name=user.first_name,
        )

        return Response({'message': 'OTP sent to your email.'}, status=status.HTTP_200_OK)

class VerifyForgotPasswordOTPView(APIView):
    permission_classes = (permissions.AllowAny,)

    def post(self, request):
        serializer = VerifyOTPSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data['email']
        otp_code = serializer.validated_data['otp_code']

        try:
            user = User.objects.get(email=email)
            from .models import OTPVerification
            otp = OTPVerification.objects.filter(user=user, purpose='forgot_password').order_by('-created_at').first()
            
            if not otp or otp.otp_code != otp_code or not otp.is_valid():
                return Response({'error': 'Invalid or expired OTP'}, status=status.HTTP_400_BAD_REQUEST)
            
            # OTP is valid, frontend can proceed to reset password
            return Response({'message': 'OTP Valid'}, status=status.HTTP_200_OK)
        except User.DoesNotExist:
            return Response({'error': 'Invalid or expired OTP'}, status=status.HTTP_400_BAD_REQUEST)

class ResetPasswordView(APIView):
    permission_classes = (permissions.AllowAny,)

    def post(self, request):
        serializer = ResetPasswordSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data['email']
        otp_code = serializer.validated_data['otp_code']
        new_password = serializer.validated_data['new_password']

        try:
            user = User.objects.get(email=email)
            from .models import OTPVerification
            otp = OTPVerification.objects.filter(user=user, purpose='forgot_password').order_by('-created_at').first()
            
            if not otp or otp.otp_code != otp_code or not otp.is_valid():
                return Response({'error': 'Invalid or expired OTP'}, status=status.HTTP_400_BAD_REQUEST)
            
            # Reset password
            user.set_password(new_password)
            user.save()
            
            # Invalidate OTP
            otp.is_verified = True
            otp.save()

            return Response({'message': 'Password reset successfully'}, status=status.HTTP_200_OK)
        except User.DoesNotExist:
            return Response({'error': 'Invalid or expired OTP'}, status=status.HTTP_400_BAD_REQUEST)
