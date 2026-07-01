from django.http import HttpResponse

def api_root(request):
    html_content = """
    <!DOCTYPE html>
    <html lang="en">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>Tune-Tournament API | Powering the Score</title>
        <script src="https://cdn.tailwindcss.com"></script>
        <link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;600;700&family=Outfit:wght@400;700&display=swap" rel="stylesheet">
        <style>
            body { font-family: 'Inter', sans-serif; }
            .heading { font-family: 'Outfit', sans-serif; }
            .glass { background: rgba(255, 255, 255, 0.03); backdrop-filter: blur(12px); border: 1px solid rgba(255, 255, 255, 0.08); }
            .glow { box-shadow: 0 0 20px rgba(16, 185, 129, 0.1); }
            .pulse { animation: pulse 4s cubic-bezier(0.4, 0, 0.6, 1) infinite; }
            @keyframes pulse { 0%, 100% { opacity: 1; transform: scale(1); } 50% { opacity: 0.7; transform: scale(1.05); } }
        </style>
    </head>
    <body class="bg-[#0a0a0b] text-white min-h-screen flex flex-col justify-center items-center p-6 overflow-hidden relative">
        
        <!-- Background Decorations -->
        <div class="absolute top-[-10%] left-[-10%] w-[40%] h-[40%] bg-emerald-500/10 rounded-full blur-[120px]"></div>
        <div class="absolute bottom-[-10%] right-[-10%] w-[40%] h-[40%] bg-cyan-500/10 rounded-full blur-[120px]"></div>

        <div class="max-w-4xl w-full relative z-10 text-center">
            
            <!-- Hero Icon -->
            <div class="mb-8 inline-block relative">
                <div class="absolute inset-0 bg-emerald-500 blur-2xl opacity-20 pulse"></div>
                <svg class="w-20 h-20 text-emerald-400 relative" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5" d="M9 19V6l12-3v13M9 19c0 1.105-1.343 2-3 2s-3-.895-3-2 1.343-2 3-2 3 .895 3 2zm12-3c0 1.105-1.343 2-3 2s-3-.895-3-2 1.343-2 3-2 3 .895 3 2zM9 10l12-3"></path>
                </svg>
            </div>

            <h1 class="heading text-5xl md:text-7xl font-bold mb-4 tracking-tight bg-gradient-to-r from-emerald-400 to-cyan-400 bg-clip-text text-transparent">
                Tune Tournament
            </h1>
            <p class="text-gray-400 text-lg md:text-xl mb-12 font-light max-w-2xl mx-auto">
                Next-generation music ranking ecosystem. Powering comparisons, leaderboards, and tournament analytics.
            </p>

            <!-- Main Documentation CTA -->
            <a href="/swagger/" class="inline-flex items-center px-8 py-3 bg-emerald-500 hover:bg-emerald-400 text-black font-semibold rounded-full transition-all duration-300 transform hover:scale-105 active:scale-95 mb-16 shadow-[0_0_30px_rgba(16,185,129,0.3)]">
                Explore Documentation
                <svg class="w-4 h-4 ml-2" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M14 5l7 7m0 0l-7 7m7-7H3"></path></svg>
            </a>

            <!-- Endpoints Grid -->
            <div class="grid grid-cols-2 md:grid-cols-5 gap-4">
                <a href="/swagger/#/auth" class="glass p-6 rounded-2xl hover:bg-white/10 transition-all duration-300 group">
                    <div class="text-emerald-400 mb-2 group-hover:scale-110 transition-transform">
                        <svg class="w-6 h-6 mx-auto" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 15v2m-6 4h12a2 2 0 002-2v-6a2 2 0 00-2-2H6a2 2 0 00-2 2v6a2 2 0 002 2zm10-10V7a4 4 0 00-8 0v4h8z"></path></svg>
                    </div>
                    <span class="text-xs font-semibold tracking-widest uppercase text-gray-500 group-hover:text-emerald-300 transition-colors">Auth</span>
                    <p class="text-[10px] text-gray-600 mt-1">login · register · OTP</p>
                </a>
                
                <a href="/swagger/#/music" class="glass p-6 rounded-2xl hover:bg-white/10 transition-all duration-300 group">
                    <div class="text-emerald-400 mb-2 group-hover:scale-110 transition-transform">
                        <svg class="w-6 h-6 mx-auto" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 19V6l12-3v13M9 19c0 1.105-1.343 2-3 2s-3-.895-3-2 1.343-2 3-2 3 .895 3 2z"></path></svg>
                    </div>
                    <span class="text-xs font-semibold tracking-widest uppercase text-gray-500 group-hover:text-emerald-300 transition-colors">Music</span>
                    <p class="text-[10px] text-gray-600 mt-1">library · import · leaderboard</p>
                </a>

                <a href="/swagger/#/tournaments" class="glass p-6 rounded-2xl hover:bg-white/10 transition-all duration-300 group">
                    <div class="text-emerald-400 mb-2 group-hover:scale-110 transition-transform">
                        <svg class="w-6 h-6 mx-auto" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"></path></svg>
                    </div>
                    <span class="text-xs font-semibold tracking-widest uppercase text-gray-500 group-hover:text-emerald-300 transition-colors">Rank</span>
                    <p class="text-[10px] text-gray-600 mt-1">matchup · record</p>
                </a>

                <a href="/swagger/#/exports" class="glass p-6 rounded-2xl hover:bg-white/10 transition-all duration-300 group">
                    <div class="text-emerald-400 mb-2 group-hover:scale-110 transition-transform">
                        <svg class="w-6 h-6 mx-auto" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"></path></svg>
                    </div>
                    <span class="text-xs font-semibold tracking-widest uppercase text-gray-500 group-hover:text-emerald-300 transition-colors">Export</span>
                    <p class="text-[10px] text-gray-600 mt-1">songs · history · platform</p>
                </a>

                <a href="/swagger/#/integrations" class="glass p-6 rounded-2xl hover:bg-white/10 transition-all duration-300 group">
                    <div class="text-emerald-400 mb-2 group-hover:scale-110 transition-transform">
                        <svg class="w-6 h-6 mx-auto" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 7h12m0 0l-4-4m4 4l-4 4m0 6H4m0 0l4 4m-4-4l4-4"></path></svg>
                    </div>
                    <span class="text-xs font-semibold tracking-widest uppercase text-gray-500 group-hover:text-emerald-300 transition-colors">Sync</span>
                    <p class="text-[10px] text-gray-600 mt-1">spotify · apple music</p>
                </a>
            </div>

            <!-- Footer Badge -->
            <div class="mt-20 flex items-center justify-center space-x-2 text-gray-600 text-sm tracking-wider">
                <span class="w-2 h-2 rounded-full bg-emerald-500 animate-pulse"></span>
                <span>SYSTEM ONLINE</span>
                <span class="px-2">|</span>
                <span>v1.0.4 PRODUCTION</span>
            </div>

        </div>

        <!-- Mouse following halo effect (optional/bonus via subtle CSS) -->
        <div class="fixed inset-0 pointer-events-none opacity-20" style="background: radial-gradient(600px circle at var(--mouse-x, 50%) var(--mouse-y, 50%), rgba(16, 185, 129, 0.08), transparent 40%);"></div>

    </body>
    </html>
    """
    return HttpResponse(html_content)
