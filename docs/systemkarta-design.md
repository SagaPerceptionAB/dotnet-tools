# Systemkartans design

Reglerna för hur kartan i `systemmap/src/SystemMap/Web/` ser ut och beter sig. De gäller kartan både som egen sida, i `testgen ui` och i en app med `MapSystemMap()`.

## Ett levande nätverk

- Kartan är ett nätverk ritat med Cytoscape.js och layouten fcose, inte kolumner, ramar eller rutnät. Användaren avvisade en version med fasta kolumner som för fyrkantig och svårläst.
- Projekten är mjuka ytor med sina klasser i, och integrationerna är runda noder utanför systemet. Noderna får en ikon för sin typ (databas, kö, HTTP och så vidare), inte en egen figur per typ som cylinder eller rör. Typen står alltid i text och som ikon, aldrig bara som färg.
- Kartan rör sig mjukt: noder flyttas till sin nya plats när riktning, nivå eller urval ändras, och hover visar vad som hör ihop.

## Ordningen

- Det som anropar står före det som anropas: anrop, sedan projekten i anropsordning, sedan integrationerna. Riktningen (`→` eller `↓`) väljer axeln, och placeringen inom ett lager räknar fcose ut.
- Ytor får inte överlappa, och noderna sorteras så att pilarna korsar varandra så lite som möjligt. Kartan ska ändå förbli ett nätverk och inte bli en kolumn.
- Klasserna inne i ett projekt står i steg efter anropsdjup: ingångar, sedan tjänster och klienter, sedan lagren.
- Anrop grupperas efter sökvägsområde (till exempel `/v1/auth`), och en grupp ritas med en pil, inte en per anrop.

## En rad med kontroller

- Kartan fyller hela ytan. Ovanför den finns en enda rad: Anrop (sökbar lista), Riktning, nivåvalen i listorna, Tema, Visa (förklaring och valet om det som ingen ingång når) och exporten till Mermaid som en ikonknapp.
- Det som inte alltid behövs döljs tills det behövs: skillnader och varningar syns bara när det finns några, och Visa-knappen syns bara när det finns något att visa.
- Ingen rad för solutionen, ingen ingress, ingen separat teckenförklaring eller textvy, och ingen meny som döljer valen. Kartan ritas direkt, som Swagger.
