import Foundation

// Official Minecraft 1.21.1 16x16 PNG textures (base64) + HUD Heart & Cute Pixel Grids
struct SpriteAsset {
    let key: String
    let name: String
    let pngBase64: String?
    let palette: [Character: String]?
    let grid: [String]?
}

enum SpritesData {
    static let all: [SpriteAsset] = [
        SpriteAsset(key: "poppy", name: "Poppy", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAcUlEQVQ4y2NgGAW0B28NdP7PVpL6T5bG/aqaYM0w9kU2TtI0lygzg2mSXQHSgIzJ8gLIZgU3tf9qUar/yQ5AsXYGBq9+DfIMEEhGNQDEJwuADCBZM7LftQu0wAaA+CSFB8iQaFczMA3CZDkf5hJ8BgAAxodHN8UEDfgAAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "mace", name: "Mace", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAMAAAAoLQ9TAAAAUVBMVEWHibWAhbB9grBsdqtic6peb6FXbJ1rU2Z+PixTSVt2OSdqMSJeLx9QJxoAAAC/zue1pcqZoa56gsR8hJFmbHpQY5BVXGlCR1IjQmkuMzseIil9yPOhAAAAD3RSTlMAAAAAAAAAAAAAAAAAAAAnp8O0AAAAgklEQVR42k3K2xKDIAyE4dQDPVjXKsJC3v9BG6B22JvM908E18h6pGl5cN+ISMjfcd80K6T6Zc7eCn7BTDOjtgCe3vuNtNI+StlJzWwBd+jZ/K5hlHCYilGCG8KRoMUrxDyFT7o9ocUW3GweRqw2lADz5HBNyCPNDl04FZ0hqrqg2xfZ/BBADZQUEQAAAABJRU5ErkJggg==", palette: nil, grid: nil),
        SpriteAsset(key: "wooden_hoe", name: "Wooden Hoe", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAGFBMVEUAAACJZyZ1WCFrUR9oTh5JNhU3KRAgGApuiel2AAAAAXRSTlMAQObYZgAAADFJREFUeNpjQAZsaVBGolIChMFerBYCZRmLM0BAkDmEZnUvgDACC2ACDKQKMJQzoAIAZmsIOf53xE4AAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "oak_sapling", name: "Oak Sapling", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAG1BMVEUAAABXrT9Ajy9/YTlwUy4fZRlaPx4QUhBMMhRxFB0lAAAAAXRSTlMAQObYZgAAAHBJREFUeNpjQAVMEIqRIZQBBAoUGYrdGRgYGFyCyk3SGBgYhEQdStwCQSpUzFgchAQYQHItDIwgBmuJEHsAAwMDm1ugYkgGAwODakiKhVurAgOTEpuIRwaTAkibqpMAA4jBJOEIokDKPQSgjAwGBgYArKANopKCfzUAAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "bow", name: "Bow", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAaklEQVR42mNgoCfwNBP9j4xJ1tSZrv4/w08OjEFsDTnu/wQ1wjTBNCBjvJqzs7PBGrFpcHFxIax52rRpYBpdnnaaYQaAnE22ZlwhS1Azsu3oBhClGZcL6KMZm/NJ0oxuAMmaCcUA0YBczQDVGni1vuKfywAAAABJRU5ErkJggg==", palette: nil, grid: nil),
        SpriteAsset(key: "golden_sword", name: "Golden Sword", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAi0lEQVQ4y2NgIAM0xYr9h2GyNMOAvR7ff7I0v3oXTroBVNP8938ZjTRjC1UQH6SJKJtBiu9ME4YbQpJmZENebhQFKwZpArFJ8jPMABAGuYbkAEP3CsmaPc1E/2f4yYE1wgKVaENAmjvT1f9ryHGDNYA0wgwiGPogDLIZphkZwAwi6GeS/YtuA7kGAAA7UMGUTmMzfwAAAABJRU5ErkJggg==", palette: nil, grid: nil),
        SpriteAsset(key: "diamond_sword", name: "Diamond Sword", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAMAAAAoLQ9TAAAAJFBMVEUAAAAOPzYIJSAz68uk/fArx6weincVY1VoTh5JNhUoHguJZycazUdMAAAAAXRSTlMAQObYZgAAAExJREFUGNN1jsENwDAMAgGndpLuv29/jZFa/+4QwkA/ks5jyPky8cHxwyQAxslZNAaYiux9Zlb4A0XjNcVu1r0hvYacGwB0Rq0OSC4ehwkBE0lygnsAAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "diamond_pickaxe", name: "Diamond Pickaxe", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAHlBMVEUAAAAz68srx6wnspqJZydoTh5JNhUOPzYoHgsIJSBDqdTeAAAAAXRSTlMAQObYZgAAAEZJREFUeNpjwArKywvANLuQsXoqmFU509iDAQKSLCE0W4TRBDAjpWHyBIgAw+QJEAGGSRMgAgwTJ0AEGDihAlAtUEYHms0AO88PQ5cytswAAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "bone", name: "Bone", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAElBMVEUAAAD///38++3o5dLLxqV7fmuVDo9QAAAAAXRSTlMAQObYZgAAAEBJREFUeNpjQAUsJlCGs2oAhOEkZAplKLtClCiFBkAEVBmgAgEMKAIuUAFjQYgAs6JgANR0YahSVxMogyEU1QEAGS0HkMqcmpYAAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "diamond", name: "Diamond", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAIVBMVEUAAAD////V//ah++hK7dks4NggxbUaqqcckZoRcnoUXlN/hNeyAAAAAXRSTlMAQObYZgAAAF1JREFUeNpjwApmzoTQnIJCE8CMiS5GWWABEWNltwVghpCQC4gx0dHFuKwKxHByNm4DM8SMTdpBjEku5eVpXUAGl3taWtkCECM8La0YxGBY4WKcBTaZa9WqBUg2AwByXRcdUQ3W3QAAAABJRU5ErkJggg==", palette: nil, grid: nil),
        SpriteAsset(key: "emerald", name: "Emerald", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAIVBMVEUAAADb/+uv/c2C9q1B84QX3WIAqiwAlSkAexgAUwAALQC5+lfcAAAAAXRSTlMAQObYZgAAAENJREFUeNpjwApmzoTQnCKuE8CMiSpuUWABIRW31AUghmqQWhmUYdaGxgg2a4UyPEpBDIZpFe1WEAPTgTJgsGoVVpsBDRwS6h42ddsAAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "gapple", name: "Golden Apple", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAHlBMVEUAAAD+/+b2+JLq7lfsy0XbohOyZBF1KAJUJAlUEglKVtcNAAAAAXRSTlMAQObYZgAAAFxJREFUeNpjQAHsMEYGjFEAodjS2wvAdGBESjiIlWokKGRaDmIYGxs7h4MYzs4uzp5ARmmIa0gwmBEa6hocCTI21DXUdQKIkRrqEgZiMEwLS81kAAHO8soJSC4AAKL1E97Kij+BAAAAAElFTkSuQmCC", palette: nil, grid: nil),
        SpriteAsset(key: "clock", name: "Clock", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAJ1BMVEUAAAD797f99V///wD61krMzADpsRXclhOyZBFJaNg6U6x1KAIYFhaXvgRuAAAAAXRSTlMAQObYZgAAAINJREFUeNpjAIKODgYw6FByAbM4krKWuTUAGW1aS6OWZAAZTauMjWd5A2XUVhobz0zZwMChtXKy5cwlQIbXyolaYIbHmUM+Z1o2MHCrCKokqaQAGUUuLmlp7hsYGLYruaS5VDMwMOwoV1Kp6AYyuNvLOzo2MADB7vaO3QwMYNZuBgYGAAh/KIjSNgi2AAAAAElFTkSuQmCC", palette: nil, grid: nil),
        SpriteAsset(key: "enchanted_book", name: "Enchanted Book", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAMAAAAoLQ9TAAAAPFBMVEUAAADW1ta3t7fTohbUlhqZmZlbW1ukLCtlSxfFEzmdGzeJISBUPhNSLhBEMxBsFxdEJQphFBQxIQQWEAV8/BcXAAAAAXRSTlMAQObYZgAAAG1JREFUeNp1z0EWgyAMBNA0NA0WwTG5/101Ik9dOLv5ZBbQa8zsWWvOlyxLzREbr6pTbi3kPJ7/0yUx7hIAOy5aiO4Vv5jwIZoShIXI64djhfRlFsMpgGgRgzt1EeZSeh2CskYdAvhKt7j76683mGkGwVjE2/sAAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "writable_book", name: "Book and Quill", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAMFBMVEUAAADe3t7W1tbKysq3t7etra2ZmZl/f39sbGxbW1t1Mh5sLBldIhBNGAc5EAMWEAVwwMc9AAAAAXRSTlMAQObYZgAAAHVJREFUeNpjQALCAe8egGhmQbnTa8EMccFVuy4AGU+Ni+NWA4XenQoMlHsFFLqzerGE1LvVbxnundplYbr63QSGez6rBRvfpSQw/FE5FdiY4vaWgf+Qz+Nmt3f/GYBCKRZvgTRQyO0FiAYKgfkgof8MH5DcAABzoDDwD9IkHAAAAABJRU5ErkJggg==", palette: nil, grid: nil),
        SpriteAsset(key: "cake", name: "Cake", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAMAAAAoLQ9TAAAAM1BMVEUAAAD//f7/+OL15sbVyKzwc1rHYSS4XSevWCPoNTWnUyCXSRrTIS2NQySwITJvMhg9HQvvivntAAAAAXRSTlMAQObYZgAAAHZJREFUeNptj0ESxCAIBIVhNRJd8//XZsBUTmkPVLfFgfKJPbwKTbCTQeQvYwiBhVN1/PrgjGIqomJ9GEdXy40e6xo/iKAqSaczLGgCGn2VdWKH7VdZ07Fd4TPC2ZrDm09MdwaW2uIdh/uks6xWKxOVnlwPn5ff7TkEkIU9dpsAAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "nether_star", name: "Nether Star", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAHlBMVEUAAAD9/6ja4uLg4nfL1ta5ycnS0gCIpKRkkJBVa2uOynhjAAAAAXRSTlMAQObYZgAAAEpJREFUeNpjwA4aoDRHJZTRrj4BwmgVhTA6SkQqQSyOUhcR10qQCkXBZMHwCSARV9NwsL6ZJaKVENVTxaHap7tDGZyVDFAwAdliAFlNENjnSBVaAAAAAElFTkSuQmCC", palette: nil, grid: nil),
        SpriteAsset(key: "elytra", name: "Elytra", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAG1BMVEUAAACPj7OMjIx/f5hzc3Nwbo1paWlLS0s1NTXBGAVdAAAAAXRSTlMAQObYZgAAAGNJREFUeNptzbENgDAQA8DvnBY2ADaAMEEUMQAJE4BESUUoXYW1+VDnpbevs9QuPW/626VkVXAN0dhLMHZEO1DQT8TUK9xMrFZhPRGcYo9EXChyBxp/ikjeaI4Co5FZwPKV6Q9t5hZq0HxRVgAAAABJRU5ErkJggg==", palette: nil, grid: nil),
        SpriteAsset(key: "totem", name: "Totem of Undying", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAHlBMVEUAAAD9++747qXq24TRp11B5n/Fh0IAu0agWyOFQA8RGs9sAAAAAXRSTlMAQObYZgAAAGZJREFUeNpjQAIcHR0NYEazsbEFmDFZUMkSzJjiZOIJZkwMcYwEM6YWqlaCGdOcTDLBmjuTzWYADeAwmeyWkpkygYFhZpOQscdMsIEuLplgxTM6OjrBDE63tAlQRgqEwTBzJgMDAwCBcRls3IDM1wAAAABJRU5ErkJggg==", palette: nil, grid: nil),
        SpriteAsset(key: "ender_pearl", name: "Ender Pearl", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAIVBMVEUAAACM9OIszbE0mYglhHQbe2sQXlELTUIMNzAGOTEDJiC5a2thAAAAAXRSTlMAQObYZgAAAFtJREFUeNpjwAo4OqB0swmE1WyS5rIAJGAiVJ7mBWIYas4szwLJOM1aNb0MKLc4HchwAzKWgBhmQAaXe+XMIisGIMOtvFwRpJhhabozUAYktCxtFZACsVYh2wwA2BYa2KT1S0MAAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "axolotl_bucket", name: "Bucket of Axolotl", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAMAAAAoLQ9TAAAAOVBMVEUAAAD/////4vP8yOfY2NjpjtWoqKjycJOWlpbgYJTWTomxV55ycnJEb+nRNnQ0X9ojT8w1NTU6AGzhAOAvAAAAAXRSTlMAQObYZgAAAHJJREFUeNpFzlESwyAIBFBbcbXGiuT+h40Jq+FD5MnOGO76BTavHHK9e50Xf8jx+1TM3KnnHCaelZF3wyM2EmuYg9qhquMwIwiSjb+lVhb02KHz2IAOoPUGAkQEWtqGJh8BJjASzIEzMyiEJVzYYrZ+dQG/aAXHrFzbwgAAAABJRU5ErkJggg==", palette: nil, grid: nil),
        SpriteAsset(key: "torch", name: "Torch", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAUUlEQVQ4y2NgGAWDHPy/wfD/fz/Df/IN+D/9PwiQbcD8+oD/ueFm5BswtdTtf6irHmUucDJVoswAilxAsRdAAWhrIEuZF6z1pClzgbmWOF4DAKo0LKGREL3rAAAAAElFTkSuQmCC", palette: nil, grid: nil),
        SpriteAsset(key: "barrier", name: "Barrier", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAZElEQVQ4y2NgoCbYx8j4/zEDA14MUoNVMyGNyHgjEOO0GacNaJagGEKKZphlWA0gRjOMT7QB2FxHtAG4vEaUAfjChaABhAIVrwHExghWA0iJThQDKE5IILCRkqSMbAgxmKo5GAAaB9eijgvreAAAAABJRU5ErkJggg==", palette: nil, grid: nil),
        SpriteAsset(key: "diamond_helmet", name: "Diamond Helmet", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAGFBMVEUAAAD///+h++hK7dkgxbUaqqcOPzYIJSASzXVWAAAAAXRSTlMAQObYZgAAADtJREFUeNpjwAvY0tISwIwUY+NwsICTkLFrAYhhpGziAmYYp6WHgBlm5eUlMEYpmOEOZTCkMzCUMxAFAO7pDb5r4fEVAAAAAElFTkSuQmCC", palette: nil, grid: nil),
        SpriteAsset(key: "compass", name: "Compass", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAoklEQVQ4y82Tyw2AIBBEKUKjXXCiDGMHnKiEaqjCOuhmzZAMQVw/RzaZoMvMCwIaM2Q550TT72BKqSjGKN77Or6C1mWpZpistRehh3kIXjWsBZ9AFwhensIhBBXyC7Bvm8g0lfETgE3TIAD0YezTDYAmqw0c81yf4YGwIhWQcy5iYVXs8SgRvgHaz2CAId4JHqEabiEtqAdw/vNG0thrzB/vBGBOD7CWHulfAAAAAElFTkSuQmCC", palette: nil, grid: nil),
        SpriteAsset(key: "gold_ingot", name: "Gold Ingot", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAG1BMVEUAAAD//////eD99V/61krpsRXclhOyZBF1KALSidGuAAAAAXRSTlMAQObYZgAAAFpJREFUeNpjwAHKIRR7uUsBmFtsbGwO4jobGxubNDAUGYOAkgVDibKxsZGSmQdDiZGxknJYGpBhImSalhbiwVBqAqYbGNhDTNNCOxoYGBhKXSM6IOZWNGC3FwCLuxUEBRwUswAAAABJRU5ErkJggg==", palette: nil, grid: nil),
        SpriteAsset(key: "lava_bucket", name: "Lava Bucket", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAJ1BMVEUAAAD////Y2Njk0lyoqKjjjD+2jHuWlpaff3hycnLMRih/Piw1NTWgo7oyAAAAAXRSTlMAQObYZgAAAGFJREFUeNpjQAI8Z84cANNH27LWgFgnFpsGR+UAGaeCg01N1wAZR3YFL7aqATIOee/eFQlmKKm4r/QBMRRV3GeCGEcUoSInQSIgNTxANdMPgBhOKuVABkiRSmUN3FIkNwAAVOgi6ao+E70AAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "painting", name: "Painting", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAkklEQVQ4y2NgoDVITk7+T5FmU1NTMCZZM7JGNTU1woZsnJ/xf3KRFxhXuPCjsLHhZBtRVANBiqd1VfyfN62bIAapw2oATMHmdfP/nzi6FwODxGFqMAwAOQufZnRDcBqATzMMU8UAkJcp8gJIPVYDiA1ErC4gJRoxDAAFCgzDEgu2hAXCoESH4QU1Gc7/pGKq5FYAXwx7sb9dWx8AAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "bundle", name: "Bundle", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQBAMAAADt3eJSAAAAHlBMVEUAAADfw423mWPNe0amVyyBVjR9QDRiMiBPKxBCHgFdKJCFAAAAAXRSTlMAQObYZgAAAHhJREFUeNptyjEOgkAUhOHpjPfYYK3LCYAQT6C9rkJpgb61oyAs21GRndvyQs1ffckM9pIPtg51Ixu6yCS94ncl6XW5lS1Tq3i5fBqaWb/ZM6+/xOgK4+M9Ijh7MYWPWN6VPZ+mP1JXWvNQHIOrMpEZYAriCY0asAI94CR8urN3ywAAAABJRU5ErkJggg==", palette: nil, grid: nil),
        SpriteAsset(key: "music_disc", name: "Music Disc", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAgElEQVQ4y2NgGJ5AUVHxPzomSZODgwMGxmsYNk2BgYFwGsZGNgyrZmTFPv8Z4BjdUBRDYAYgS4I0yWcw/FdTUwPT2AzBMACbIcguQPcKigEgm9D9jxwG6OEDUo8SDoKCgmBBGMYWC8jyIPUYMQEShGFkxciaYJhgmkBWTLSmoQsAWjLBrfzuqzsAAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "paper", name: "Paper", pngBase64: "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAd0lEQVQ4y9WRSwrAIAxEvX1u4x28RO7Qdte1YJnCgFZTP4tCA0EQ35sQnftFee8Tehne9iOp6pyEqQBjPO+GaEjCVIJ5QygiaTi11XhTSQhayc8pCskMzF1UE+CiJ+FvmDt4kzDVhC0JzhBCH2xJCE7BuWQJ/Lwu2PhVdE0qW9YAAAAASUVORK5CYII=", palette: nil, grid: nil),
        SpriteAsset(key: "heart", name: "HUD Heart", pngBase64: nil, palette: ["k": "#000000", "r": "#FF1313", "d": "#B80000", "w": "#FFFFFF", "p": "#FF6B6B"], grid: ["................", "................", "..kkkk....kkkk..", ".krrrrk..krrrrk.", "krwwrrrkkrpprrrk", "krwrrrrkkrrrrrrk", "krrrrrrrrrrrrrrk", "krrrrrrrrrrrrddk", ".krrrrrrrrrrddk.", "..krrrrrrrrddk..", "...krrrrrrddk...", "....krrrrddk....", ".....krrddk.....", "......kddk......", ".......kk.......", "................"]),
        SpriteAsset(key: "coffee", name: "Coffee Mug", pngBase64: nil, palette: ["k": "#261C17", "s": "#CFCFCF", "w": "#F5F2EB", "d": "#C9C3B8", "c": "#6B3E26", "l": "#9C6140"], grid: ["................", ".....s...s......", "......s...s.....", ".....s...s......", "...kkkkkkkk.....", "..kclllllcckkk..", "..kcccccccckwwk.", "..kwwwwwwwwk..k.", "..kwwwwwddwk..k.", "..kwwwwwwwdkwwk.", "..kwwwwwwddkkk..", "..kwwwwwdddk....", "...kddddddk.....", "....kkkkkk......", "................", "................"]),
        SpriteAsset(key: "cat", name: "Pixel Cat", pngBase64: nil, palette: ["k": "#221A18", "w": "#FFF8F0", "o": "#F08C36", "d": "#C9691C", "p": "#FF9EB5", "s": "#E3D5C5", "y": "#F08C36"], grid: ["................", "..kk........kk..", ".kwwk......kook.", ".kwpwkkkkkkodok.", ".kwwwwoooooodok.", ".kwwwwwooooodok.", ".kwwwwwwwwwwoyk.", ".kwwkwwwwwwkwok.", ".kwwwwwppwwwwsk.", ".kwwwwwwwwwwwsk.", "..kwwwkwwkwwsk..", "...kssssssssk...", "....kkkkkkkk....", "................", "................", "................"]),
        SpriteAsset(key: "moon", name: "Sleepy Moon", pngBase64: nil, palette: ["k": "#4A3C12", "y": "#FFE866", "l": "#FFF7B2", "d": "#D9B326", "s": "#99D6FF"], grid: ["................", "............s...", "......kkkk......", "....kklllyk.....", "...klllyyk......", "..klllyyk....s..", "..klllyk........", "..klyyyk........", "..klyyyk........", "..klyyyyk.......", "...klyyyyk..k...", "....kdyyyyyyk...", ".....kkddddk....", ".......kkkk.....", "................", "................"]),
        SpriteAsset(key: "laptop", name: "Code Laptop", pngBase64: nil, palette: ["k": "#1A1E29", "s": "#262C3D", "g": "#4AEDD9", "y": "#FFE866", "m": "#FF6B9D", "a": "#CFD6E6", "d": "#8D96AB"], grid: ["................", "................", "..kkkkkkkkkkkk..", ".kssssssssssssk.", ".ksggggssyysssk.", ".kssssssssssssk.", ".kssmmmssgggssk.", ".kssssssssssssk.", ".ksyyyssmmssssk.", ".kssssssssssssk.", ".kkkkkkkkkkkkkk.", "kaaaaaaaaaaaaaak", "kddddddddddddddk", ".kkkkkkkkkkkkkk.", "................", "................"]),
    ]

    static let byKey: [String: SpriteAsset] = Dictionary(uniqueKeysWithValues: all.map { ($0.key, $0) })

    static let aliases: [String: String] = [
        "sword": "golden_sword",
        "gold_sword": "golden_sword",
        "pickaxe": "diamond_pickaxe",
        "book": "enchanted_book",
        "quill": "writable_book",
        "apple": "gapple",
        "golden_apple": "gapple",
        "star": "nether_star",
        "axolotl": "axolotl_bucket",
        "sapling": "oak_sapling",
        "hoe": "wooden_hoe",
        "flower": "poppy",
        "pearl": "ender_pearl",
        "undying": "totem",
        "code": "laptop",
        "sleep": "moon",
        "mug": "coffee",
        "error": "barrier",
        "offline": "barrier",
        "disconnect": "barrier",
        "no": "barrier",
        "helmet": "diamond_helmet",
        "equip": "diamond_helmet",
        "audio": "diamond_helmet",
        "airpods": "diamond_helmet",
        "loot": "gold_ingot",
        "gold": "gold_ingot",
        "drive": "gold_ingot",
        "lava": "lava_bucket",
        "trash": "lava_bucket",
        "void": "lava_bucket",
        "image": "painting",
        "photo": "painting",
        "zip": "bundle",
        "archive": "bundle",
        "music": "music_disc",
        "video": "music_disc",
        "file": "paper"
    ]

    static func resolve(_ raw: String) -> SpriteAsset? {
        let k = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if let hit = byKey[k] { return hit }
        if let alias = aliases[k], let hit = byKey[alias] { return hit }
        return nil
    }
}
