module.exports = {
    // Hover styles only where a pointer can hover, so taps never leave a stuck hover.
    future: { hoverOnlyWhenSupported: true },
    // Dark is a palette, never the OS: dark: utilities apply under the dark palettes (styles/tokens.css).
    darkMode: ['variant', ':is([data-theme="rose-pine-moon"], [data-theme="xbox-neon"]) &'],
    content: [
        "./pages/**/*.{js,ts,jsx,tsx}",
        "./components/**/*.{js,ts,jsx,tsx}",
    ],
    theme: {
        extend: {
            // The site palette (styles/tokens.css): text-primary, text-secondary, bg-page, bg-fill, bg-nav-fill.
            colors: {
                primary: 'var(--color-primary)',
                secondary: 'var(--color-secondary)',
                page: 'var(--color-bg)',
                fill: 'var(--color-fill)',
                'nav-fill': 'var(--color-nav-fill)',
                accent: 'var(--color-accent)',
            },
            fontFamily: {
                // The typeface changer's choice (styles/fonts.css); Lars by default.
                sans: ['var(--font-body)'],
                'lars-slant': ['"Lars Slant"', 'Lars', '"Lars Fallback"', 'sans-serif'],
            },
            spacing: {
                '128': '32rem',
            },
            animation: {
                'fade-in': 'fadeIn 0.5s ease-out forwards',
                'reveal': 'reveal 0.4s cubic-bezier(0.16, 1, 0.3, 1) forwards',
            },
            keyframes: {
                fadeIn: {
                    '0%': { opacity: 0 },
                    '100%': { opacity: 1 },
                },
                reveal: {
                    '0%': {
                        opacity: '0',
                        filter: 'blur(6px)',
                        transform: 'translateY(6px)',
                    },
                    '100%': {
                        opacity: '1',
                        filter: 'blur(0px)',
                        transform: 'translateY(0)',
                    },
                },
            },
        },
    },
    plugins: [
        require('@tailwindcss/typography'),
        function ({ addUtilities, theme }) {
            const newUtilities = {}
            for (let i = 1; i <= 20; i++) {
                newUtilities[`.animation-delay-${i * 100}`] = {
                    'animation-delay': `${i * 0.05}s`,
                }
            }
            addUtilities(newUtilities)
        },
    ],
}
