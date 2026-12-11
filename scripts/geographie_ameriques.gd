## La GÉOGRAPHIE des Amériques, très simplifiée : des contours en longitude/latitude.
##
## Ce fichier ne contient que des données (des constantes). C'est GenerateurCarte qui s'en
## sert pour dessiner le continent sur la grille de cases, puis ajoute du « bruit » pour que
## chaque partie soit un peu différente (côtes, climat, forêts…).
##
## Chaque point est un Vector2(longitude, latitude) : la longitude est négative à l'ouest
## de Greenwich, la latitude négative au sud de l'équateur.
class_name GeographieAmeriques
extends RefCounted

## Le cadre de la carte : longitudes des bords gauche et droit, latitudes du haut et du bas.
const LON_OUEST := -130.0
const LON_EST := -20.0
const LAT_NORD := 72.0
const LAT_SUD := -58.0

## Les grandes masses de terre (polygones).
const CONTINENTS := {
	"nord": [
		Vector2(-130, 72), Vector2(-130, 56), Vector2(-127, 51), Vector2(-124.5, 48.5), Vector2(-124, 43), Vector2(-122.5, 38),
		Vector2(-120.5, 34.6), Vector2(-117.3, 33), Vector2(-115.8, 30.5), Vector2(-114, 28), Vector2(-112, 25.5), Vector2(-109.8, 22.8),
		Vector2(-110.5, 24.8), Vector2(-112.8, 28.5), Vector2(-114.6, 31.6), Vector2(-112.5, 29.5), Vector2(-110.5, 27.5), Vector2(-108.5, 25.2),
		Vector2(-106, 22.8), Vector2(-105.3, 20.4), Vector2(-102.5, 17.9), Vector2(-99, 16.6), Vector2(-95.5, 15.8), Vector2(-92.3, 14.5),
		Vector2(-89.5, 13.4), Vector2(-87.4, 12.9), Vector2(-86, 11.2), Vector2(-85.7, 9.9), Vector2(-84, 8.9), Vector2(-82, 8.2),
		Vector2(-80.3, 7.4), Vector2(-78.5, 7.8), Vector2(-77.3, 8.4), Vector2(-77.6, 8.9), Vector2(-79.5, 9.6), Vector2(-81.5, 8.9),
		Vector2(-83.4, 10.6), Vector2(-83.5, 13), Vector2(-83.3, 15), Vector2(-85.5, 16), Vector2(-88.2, 15.8), Vector2(-88.3, 17.5),
		Vector2(-87.4, 19.8), Vector2(-87, 21.5), Vector2(-88.8, 21.5), Vector2(-90.4, 21), Vector2(-90.6, 19.4), Vector2(-92.5, 18.6),
		Vector2(-94.6, 18.1), Vector2(-96.2, 19.2), Vector2(-97.3, 21.4), Vector2(-97.6, 24.5), Vector2(-97.3, 27.5), Vector2(-95.3, 28.8),
		Vector2(-93.5, 29.7), Vector2(-91, 29.3), Vector2(-89.3, 29.1), Vector2(-88.8, 30.4), Vector2(-86.5, 30.4), Vector2(-84.5, 29.8),
		Vector2(-83.2, 29), Vector2(-82.6, 27.4), Vector2(-81.6, 25.8), Vector2(-80.4, 25.1), Vector2(-80, 26.5), Vector2(-80.6, 28.6),
		Vector2(-81.4, 30.5), Vector2(-80.9, 32.1), Vector2(-79.2, 33.3), Vector2(-77.8, 34), Vector2(-75.6, 35.3), Vector2(-75.9, 36.9),
		Vector2(-75.2, 38.6), Vector2(-74, 40.4), Vector2(-71.9, 41.1), Vector2(-70, 41.6), Vector2(-70.6, 42.7), Vector2(-70.2, 43.7),
		Vector2(-67.8, 44.5), Vector2(-66.4, 45), Vector2(-64.5, 45.4), Vector2(-66, 44), Vector2(-65.5, 43.5), Vector2(-63.5, 44.6),
		Vector2(-61, 45.3), Vector2(-60.2, 46.2), Vector2(-61.5, 47), Vector2(-64.4, 46.4), Vector2(-64.8, 47.8), Vector2(-65.4, 48.9),
		Vector2(-68.5, 49), Vector2(-66.5, 50.1), Vector2(-62, 50.2), Vector2(-59, 50.6), Vector2(-57, 51.6), Vector2(-56, 52.7),
		Vector2(-56.6, 54.2), Vector2(-59.5, 55.4), Vector2(-61.5, 56.6), Vector2(-62.5, 58), Vector2(-64.4, 60.2), Vector2(-63, 62),
		Vector2(-62, 66), Vector2(-64, 68.5), Vector2(-66, 72),
	],
	"sud": [
		Vector2(-77.6, 8.9), Vector2(-76.8, 8.2), Vector2(-76, 9.5), Vector2(-75.5, 10.8), Vector2(-74.2, 11.2), Vector2(-72.3, 12.3),
		Vector2(-71.5, 11.4), Vector2(-71.3, 10.3), Vector2(-70.2, 11.6), Vector2(-68.3, 10.6), Vector2(-66, 10.6), Vector2(-63, 10.7),
		Vector2(-61.6, 10.3), Vector2(-60.5, 8.6), Vector2(-58.5, 7), Vector2(-57, 6), Vector2(-55, 5.9), Vector2(-53, 5.5),
		Vector2(-51.5, 4.4), Vector2(-50.5, 2.2), Vector2(-50, 0.5), Vector2(-48.5, -0.8), Vector2(-46, -1), Vector2(-44.4, -2.6),
		Vector2(-41.5, -2.9), Vector2(-39, -3.7), Vector2(-37.2, -4.9), Vector2(-35.2, -5.6), Vector2(-34.8, -7.6), Vector2(-35.3, -9.4),
		Vector2(-37.3, -11.6), Vector2(-38.6, -13.5), Vector2(-39, -16.4), Vector2(-39.7, -19.3), Vector2(-40.9, -21.8), Vector2(-43, -23),
		Vector2(-45.5, -23.9), Vector2(-48.4, -26), Vector2(-48.6, -28.5), Vector2(-50.3, -30.8), Vector2(-52.5, -33.5), Vector2(-54, -34.7),
		Vector2(-56.3, -34.9), Vector2(-57.4, -35.4), Vector2(-57.3, -36.7), Vector2(-57.8, -38.2), Vector2(-62, -38.9), Vector2(-62.3, -40.9),
		Vector2(-64.9, -41.2), Vector2(-64.4, -42.8), Vector2(-65.3, -44.9), Vector2(-67.6, -46.4), Vector2(-65.9, -47.8), Vector2(-67.9, -49.9),
		Vector2(-68.6, -51.4), Vector2(-68.4, -52.3), Vector2(-69.8, -52.6), Vector2(-68.6, -53.4), Vector2(-66.5, -54.9), Vector2(-68.6, -55.3),
		Vector2(-71, -55), Vector2(-73.6, -53.2), Vector2(-75, -51.5), Vector2(-75.4, -48.6), Vector2(-74.3, -46), Vector2(-74.3, -43.5),
		Vector2(-73.6, -41.5), Vector2(-73.6, -38.5), Vector2(-73.3, -36.8), Vector2(-71.9, -33.5), Vector2(-71.5, -30.5), Vector2(-71.4, -27.5),
		Vector2(-70.6, -24.6), Vector2(-70.2, -21), Vector2(-70.3, -18.4), Vector2(-72.4, -16.9), Vector2(-75.9, -14.6), Vector2(-76.9, -12.5),
		Vector2(-78.2, -10), Vector2(-79.6, -7.7), Vector2(-81.2, -5.9), Vector2(-81.1, -4.2), Vector2(-80.2, -3.3), Vector2(-80.6, -2),
		Vector2(-80.9, -1), Vector2(-80, 0.6), Vector2(-79.6, 1.4), Vector2(-78.6, 2.6), Vector2(-77.4, 3.9), Vector2(-77.4, 6.2),
		Vector2(-78.1, 7.3),
	],
	"groenland": [
		Vector2(-56, 72), Vector2(-54.5, 69), Vector2(-53, 66.5), Vector2(-50.5, 63.5), Vector2(-48.6, 61), Vector2(-45, 59.8),
		Vector2(-42.5, 60.5), Vector2(-41, 63.3), Vector2(-38, 65.5), Vector2(-31.5, 68.2), Vector2(-24.5, 70.5), Vector2(-22, 72),
	],
	"terre_neuve": [
		Vector2(-59.4, 47.6), Vector2(-57.5, 51.5), Vector2(-55.6, 51.6), Vector2(-55.6, 49.6), Vector2(-53.4, 48.5), Vector2(-52.6, 47.4),
		Vector2(-53.7, 46.6), Vector2(-56, 47.2), Vector2(-58.4, 47.6),
	],
}

## Les îles (toujours gardées, même petites).
const ILES := {
	"cuba": [
		Vector2(-85, 22), Vector2(-83, 23.3), Vector2(-80.5, 23.6), Vector2(-77.6, 22.2), Vector2(-74.1, 20.3), Vector2(-75.4, 19.7),
		Vector2(-77.7, 19.8), Vector2(-78.5, 21.1), Vector2(-81.5, 22.1), Vector2(-84, 21.7),
	],
	"hispaniola": [
		Vector2(-74.5, 20), Vector2(-72.5, 20.1), Vector2(-70, 19.8), Vector2(-68.3, 18.7), Vector2(-68.6, 18.1), Vector2(-71.5, 17.6),
		Vector2(-74.5, 18.2),
	],
	"jamaique": [Vector2(-78.4, 18.5), Vector2(-76.2, 18.4), Vector2(-76.3, 17.8), Vector2(-78.3, 17.9)],
	"porto_rico": [Vector2(-67.3, 18.6), Vector2(-65.6, 18.6), Vector2(-65.6, 17.9), Vector2(-67.3, 17.9)],
	# La Basse-Californie : une presqu'île longue et fine, qu'une case de plus de 100 km
	# couvre mal ; rangée ici avec les îles pour qu'elle soit toujours gardée.
	"basse_californie": [
		Vector2(-117.4, 33), Vector2(-116.6, 31.4), Vector2(-115.6, 29.8), Vector2(-114.2, 28), Vector2(-112.6, 26.2),
		Vector2(-111.4, 24.4), Vector2(-109.6, 22.8), Vector2(-109.3, 23.8), Vector2(-110.4, 25.2), Vector2(-111.6, 27),
		Vector2(-113, 28.9), Vector2(-114.2, 30.6), Vector2(-114.9, 32), Vector2(-115.5, 33),
	],
	"bahamas": [Vector2(-78.2, 26.8), Vector2(-77, 26.6), Vector2(-77.4, 24.2), Vector2(-78.3, 24.6)],
	"trinite": [Vector2(-61.9, 10.9), Vector2(-60.9, 10.9), Vector2(-61, 10), Vector2(-61.9, 10.1)],
	"malouines": [Vector2(-61.4, -51.2), Vector2(-58, -51.3), Vector2(-58.2, -52.2), Vector2(-61.2, -52.1)],
}

## Les mers intérieures, creusées dans les continents.
const MERS := {
	"baie_hudson": [
		Vector2(-95, 58.8), Vector2(-92.4, 57), Vector2(-88, 56.3), Vector2(-82.5, 55.1), Vector2(-80, 51.3), Vector2(-78.8, 52.6),
		Vector2(-77, 55.6), Vector2(-76.8, 58.5), Vector2(-77.6, 60.9), Vector2(-79, 62.6), Vector2(-82.5, 64.2), Vector2(-86.5, 64.4),
		Vector2(-90.5, 63.8), Vector2(-93.5, 61.6), Vector2(-94.9, 60),
	],
	"detroit_hudson": [Vector2(-79, 61.3), Vector2(-64.6, 60.6), Vector2(-63.8, 62), Vector2(-65.5, 63.6), Vector2(-79.5, 63.4)],
	"saint_laurent": [
		Vector2(-71.5, 46.8), Vector2(-69, 48.2), Vector2(-66, 49.4), Vector2(-64.7, 48.7), Vector2(-68.5, 47.6), Vector2(-71, 46.3),
	],
}

## Les GRANDS LACS : de l'eau au milieu des terres (peints après le reste : ils ne sont
## pas reliés à l'océan). Supérieur, Michigan, Huron, Érié, Ontario.
const LACS := {
	"superieur": [Vector2(-92.1, 46.7), Vector2(-89.5, 48.0), Vector2(-86.5, 48.8), Vector2(-84.8, 47.5),
		Vector2(-84.6, 46.5), Vector2(-87.5, 46.5), Vector2(-90.5, 46.6)],
	"michigan": [Vector2(-87.9, 41.7), Vector2(-87.5, 44.5), Vector2(-87.0, 45.8), Vector2(-85.0, 46.0),
		Vector2(-85.5, 44.5), Vector2(-86.3, 42.2)],
	"huron": [Vector2(-84.5, 45.9), Vector2(-81.5, 46.2), Vector2(-80.0, 45.0), Vector2(-81.7, 43.3),
		Vector2(-82.5, 43.0), Vector2(-83.5, 44.0), Vector2(-84.0, 45.5)],
	# Le golfe de Californie : une mer étroite, tracée comme un « lac » pour qu'elle sépare
	# toujours la Basse-Californie du continent.
	"golfe_californie": [
		Vector2(-114.6, 31.6), Vector2(-113.6, 30), Vector2(-112.2, 28.3), Vector2(-110.7, 26.4), Vector2(-109.3, 24.4),
		Vector2(-108.2, 23.3), Vector2(-107.4, 23.6), Vector2(-108.4, 25.2), Vector2(-109.8, 27.2), Vector2(-111.3, 29),
		Vector2(-112.8, 30.6), Vector2(-114, 31.9),
	],
	"erie": [Vector2(-83.4, 41.7), Vector2(-81.0, 42.6), Vector2(-79.0, 42.9), Vector2(-78.9, 42.5), Vector2(-81.5, 41.5)],
	"ontario": [Vector2(-79.8, 43.3), Vector2(-77.0, 44.0), Vector2(-76.2, 43.6), Vector2(-77.5, 43.2)],
}

## Les chaînes de montagnes : [ligne brisée, force] ; force 2 = montagnes, 1 = collines.
const CRETES := [
	[[
		Vector2(-129, 64), Vector2(-124, 58), Vector2(-118, 52), Vector2(-114, 47), Vector2(-110, 43), Vector2(-107, 38),
		Vector2(-105.5, 34),
	], 2],
	[[Vector2(-121.5, 49), Vector2(-122, 44), Vector2(-120, 38.5), Vector2(-118.2, 35.5)], 2],
	[[Vector2(-108.5, 30), Vector2(-105.5, 25), Vector2(-102, 20.5), Vector2(-98, 18), Vector2(-94, 17)], 2],
	[[Vector2(-91.5, 15.4), Vector2(-87.5, 14), Vector2(-84.5, 11), Vector2(-82.8, 9)], 1],
	[[
		Vector2(-73.5, 9.5), Vector2(-75.6, 5.5), Vector2(-77.6, 1), Vector2(-78.4, -3), Vector2(-77, -8.5), Vector2(-73.5, -13),
		Vector2(-70.5, -17), Vector2(-68.8, -22), Vector2(-69.6, -28), Vector2(-70.2, -33), Vector2(-71, -38), Vector2(-71.8, -43),
		Vector2(-72.8, -48), Vector2(-73.2, -52),
	], 2],
	[[
		Vector2(-84.5, 34), Vector2(-81.6, 36.6), Vector2(-78.6, 39.4), Vector2(-75.5, 42), Vector2(-72, 44.2), Vector2(-69.5, 46),
	], 1],
	[[Vector2(-47, -14), Vector2(-44.5, -18.5), Vector2(-42.5, -21)], 1],
	[[Vector2(-104, 18.8), Vector2(-99, 19.2), Vector2(-97, 19.6)], 2],
]

## Les régions climatiques : [lon min, lon max, lat min, lat max, humidité en plus, désert forcé].
const CLIMATS := [
	[-118, -103, 23, 38, -0.6, true],    # Sonora, Mojave, Grand Bassin
	[-122, -106, 38, 46, -0.35, false],    # Grand Bassin
	[-105, -95, 30, 50, -0.25, false],    # Grandes Plaines
	[-72.5, -68.5, -30, -16, -0.7, true],    # Atacama
	[-72, -63, -52, -38, -0.45, false],    # Patagonie
	[-45, -36, -12, -4, -0.3, false],    # Sertão
	[-76, -48, -14, 5, 0.2, false],    # Amazonie
	[-75, -52, 0, 12, 0.25, false],    # Llanos, Guyanes
	[-66, -50, -36, -18, 0.3, false],    # Chaco, Pampa
	[-128, -120, 44, 60, 0.3, false],    # côte pacifique humide
	[-92, -78, 6, 20, 0.2, false],    # Amérique centrale
]

## Là où chaque nation européenne arrive (le joueur est français).
const CIBLES_NATIONS := {
	"france": Vector2(-62, 48.5),
	"angleterre": Vector2(-76.5, 36.5),
	"espagne": Vector2(-71, 18.8),
	"hollande": Vector2(-55, 5.8),
}

## Les LIEUX D'ARRIVÉE qu'on peut choisir avant la partie (longitude, latitude).
## « historique » : la région de sa nation ; « hasard » : un de ces lieux tiré au sort.
const LIEUX_ARRIVEE := [
	["historique", "Selon votre nation", null],
	["saint_laurent", "Saint-Laurent", Vector2(-62, 48.5)],
	["nouvelle_angleterre", "Nouvelle-Angleterre", Vector2(-69.5, 42.5)],
	["virginie", "Virginie", Vector2(-76.5, 36.5)],
	["floride", "Floride", Vector2(-80.2, 27.5)],
	["golfe", "Golfe du Mexique", Vector2(-91, 28.5)],
	["yucatan", "Yucatán", Vector2(-88, 20)],
	["caraibes", "Caraïbes", Vector2(-71, 18.8)],
	["guyanes", "Guyanes", Vector2(-55, 5.8)],
	["bresil", "Brésil", Vector2(-37, -10)],
	["plata", "Rio de la Plata", Vector2(-56, -35)],
	["hasard", "Au hasard", null],
]

## Le cœur du territoire de chaque tribu amérindienne.
const REGIONS_TRIBUS := {
	"iroquois": Vector2(-75, 45),
	"cherokee": Vector2(-85, 34),
	"sioux": Vector2(-99, 45),
	"apache": Vector2(-108, 31),
	"azteque": Vector2(-98, 19),
	"arawak": Vector2(-66, 8),
	"inca": Vector2(-73, -14),
	"tupi": Vector2(-47, -12),
}
