extends SceneTree
func _initialize():
	var s=preload("res://engine/football.gd").new()
	for level in 4:
		var scores=[0,0]
		for side in [-1,1]:
			for x in [-2,-1.5,-1,-0.5,0.5,1,1.5,2]:
				for z in [2,3,4,5,6]:
					s.reset([[0,0],[8,5],[-8,5],[x,-z],[10,-10],[-10,-10],[0,-21]],0,level)
					s.grise_move(side)
					for tick in 60:
						s.tick()
						if s.phase!="burst": break
					if s.phase=="decision": scores[int(x*side>0)]+=1
		print("BALANCE ",level," ",scores)
		if scores!=[40,[14,8,6,2][level]]:
			print("FAIL balance")
			quit(1)
			return
		print("PASS balance ",level)
	quit()
