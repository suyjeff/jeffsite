module.exports = {
    content: [
        "./pages/**/*.{js,ts,jsx,tsx}",
        "./components/**/*.{js,ts,jsx,tsx}",
    ],
    theme: {
        extend: {
            fontFamily: {
                // The typeface changer's choice (styles/fonts.css); Lars by default.
                sans: ['var(--font-body)'],
            },
        },
    },
}
