extends RefCounted
# Coordinates: six field players and goalkeeper. Objective passes, goal, receiver.
const DATA := [
 ["Il primo tocco", "Passa a Isagi.", [[0,12],[-5,7],[9,0],[12,-9],[-12,-11],[13,-16],[0,-21]],1,false,1],
 ["Cambio di gioco", "Servi un compagno lontano.", [[-10,15],[10,-4],[7,10],[0,-12],[-12,-14],[12,-12],[0,-21]],1,false,-1],
 ["Finalizzazione", "Segna un gol.", [[0,-10],[-12,1],[12,3],[12,-6],[-12,-7],[12,-17],[0,-21]],0,true,-1],
 ["Tiro piazzato", "Cerca un angolo della porta.", [[7,-10],[-9,-5],[12,2],[0,1],[-12,-12],[13,-14],[0,-21]],0,true,-1],
 ["Tiro a effetto", "Curva il tiro attorno al difensore.", [[0,-5],[-12,1],[12,1],[0,-12],[-11,-11],[12,-11],[0,-21]],0,true,-1],
 ["Tra le linee", "Completa un passaggio tra i marcatori.", [[0,13],[-2,-1],[12,8],[-5,5],[5,4],[12,-10],[0,-21]],1,false,-1],
 ["Triangolazione", "Due passaggi e poi gol.", [[-4,9],[6,1],[-7,-9],[0,-8],[11,-12],[-12,-15],[0,-21]],2,true,-1],
 ["Attacca lo spazio", "Servi un compagno in corsa nello spazio.", [[0,13],[-6,4],[8,3],[-1,-1],[10,-5],[-11,-8],[0,-21]],1,false,-1],
 ["Uno contro uno", "Batti Blue Lock Man.", [[1,-14],[-9,0],[10,0],[12,4],[-12,4],[12,-5],[0,-21]],0,true,-1],
 ["Chemical Reaction", "Tre passaggi e un gol.", [[0,14],[-8,4],[8,-6],[0,-6],[-12,-14],[12,-15],[0,-21]],3,true,-1],
 ["Filtrante in contesa", "Lancia nello spazio: Isagi e Rin corrono entrambi.", [[-1,12],[-5,3],[12,10],[-1,1],[10,-9],[-12,-12],[0,-21]],1,false,-1],
 ["Palla vagante", "Scegli forza e direzione: recupera un pallone libero.", [[2,12],[-8,3],[7,4],[0,-2],[12,-6],[-10,-10],[0,-21]],1,false,-1]
]
