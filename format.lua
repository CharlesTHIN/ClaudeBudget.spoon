-- Mise en forme des nombres (virgule décimale).
-- Barre des menus : une décimale sous 100, entier au-delà (largeur réduite) ; menu : deux décimales.
local F = {}

function F.fr(x, n) return (string.format("%." .. (n or 0) .. "f", x):gsub("%.", ",")) end

-- Une décimale sous 100, entier au-delà (affichage compact dans la barre des menus)
function F.nombre(x) return x >= 100 and F.fr(x, 0) or F.fr(x, 1) end

return F
