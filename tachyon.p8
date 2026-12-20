pico-8 cartridge // http://www.pico-8.com
version 43
__lua__
-- [tachyon]
-- by slimeguy6675

function vector(x,y)
	return {x=x,y=y}
end

function rectangle(x,y,w,h)
	return {x=x,y=y,w=w,h=h}
end

--global tables
objects,got_fruit={},{}
--global timers
freeze,delay_restart,sfx_timer,music_timer,ui_timer=0,0,0,0,-99
--global camera values
draw_x,draw_y,cam_x,cam_y,cam_spdx,cam_spdy,cam_gain=0,0,0,0,0,0,0.25
--global on/off state (true = on, false = off)
lvl_on_off = true
lvl_on_off_cooldown = 0

-- [entry point]

function _init()
	frames,start_game_flash=0,0
	music(40,0,7)
	lvl_id=0
end

function begin_game()
	max_djump=1
	deaths,frames,seconds_f,minutes,music_timer,time_ticking,fruit_count,bg_col,cloud_col=0,0,0,0,0,true,0,134,5
	music(0,0,7)
	load_level(1)
end

function is_title()
	return lvl_id==0
end

-- [effects]

clouds={}
for i=0,16 do
	add(clouds,{
		x=0,
		y=rnd"160",
		spd=(1+rnd"4")*0.1,
	w=32+rnd"32"})
end

particles={}
for i=0,24 do
	add(particles,{
		x=rnd"128",
		y=rnd"130",
		s=flr(rnd"1.25"),
		spd=0.025+rnd"1",
		off=rnd(),
		c=4+rnd"1",
	})
end

dead_particles={}

-- [function library]

function psfx(num)
	if sfx_timer<=0 then
		sfx(num)
	end
end

function round(x)
	return flr(x+0.5)
end

function appr(val,target,amount)
	return val>target and max(val-amount,target) or min(val+amount,target)
end

function sign(v)
	return v~=0 and sgn(v) or 0
end

function two_digit_str(x)
	return x<10 and "0"..x or x
end

function tile_at(x,y)
	return mget(lvl_x+x,lvl_y+y)
end

function spikes_at(x1,y1,x2,y2,xspd,yspd)
	for i=max(0,x1\8),min(lvl_w-1,x2/8) do
		for j=max(0,y1\8),min(lvl_h-1,y2/8) do
			if({[17]=y2%8>=6 and yspd>=0,
			[27]=y1%8<=2 and yspd<=0,
			[43]=x1%8<=2 and xspd<=0,
			[59]=x2%8>=6 and xspd>=0})[tile_at(i,j)] then
				return true
			end
		end
	end
end
-->8
-- [update loop]

function _update()
	frames+=1
	if time_ticking then
		seconds_f+=1
		minutes+=seconds_f\1800
		seconds_f%=1800
	end
	frames%=30

	if music_timer>0 then
		music_timer-=1
		if music_timer<=0 then
			music(10,0,7)
		end
	end

	if sfx_timer>0 then
		sfx_timer-=1
	end

	-- cancel if freeze
	if freeze>0 then
		freeze-=1
		return
	end

	-- restart (soon)
	if delay_restart>0 then
		cam_spdx,cam_spdy=0,0
		delay_restart-=1
		if delay_restart==0 then
			load_level(lvl_id)
		end
	end

	-- update on/off cooldown timer
	if lvl_on_off_cooldown ~= 0 then
		lvl_on_off_cooldown = lvl_on_off_cooldown - 1
	end

	lvl_on_off=set_lvl_on_off

	-- update each object
	foreach(objects,function(obj)
		if obj.type ~= laser then
			obj.move(obj.spd.x,obj.spd.y,0);
			(obj.type.update or stat)(obj)
		end
	end)

	foreach(objects,function(obj)
		if obj.type == laser then
			(obj.type.update or stat)(obj)
		end
	end)

	--move camera to player
	foreach(objects,function(obj)
		if obj.type==player or obj.type==player_spawn then
			move_camera(obj)
		end
	end)

	-- start game
	if is_title() then
		if start_game then
			start_game_flash-=1
			if start_game_flash<=-30 then
				begin_game()
			end
		elseif btn(🅾️) or btn(❎) then
			music"-1"
			start_game_flash,start_game=50,true
			sfx"38"
		end
	end
end
-->8
-- [draw loop]

function _draw()
	if freeze>0 then
		return
	end

	-- reset all palette values
	pal()
	pal(13, 140, 1)
	pal(4, 128, 1)
	pal(14, 133, 1)
	pal(12, bg_col, 1)

	-- start game flash
	if is_title() then
		if start_game then
			for i=1,15 do
				pal(i, start_game_flash<=10 and ceil(max(start_game_flash)/5) or frames%10<5 and 7 or i)
			end
		end

		cls()

		-- credits
		sspr(unpack(split"72,32,56,32,36,32"))
		?"🅾️/❎",55,72,5
		?"slimeguy6675",40,90,5
		?"original by",42,102,5
		?"maddy thorson",38,108,5
		?"noel berry",44,114,5

		-- particles
		foreach(particles,draw_particle)

		return
	end

	-- draw bg color
	cls(flash_bg and frames/5 or 12)

	-- bg clouds effect
	foreach(clouds,function(c)
		c.y+=(-1*c.spd)-cam_spdy
		rectfill(c.x,c.y,128,c.y+16-c.w*0.1875,cloud_col)
		if c.y<-24 then
			c.y=160
		elseif c.y>164 then
			c.y=-20
		end
	end)

	--set cam draw position
	draw_x=round(cam_x)-64
	draw_y=round(cam_y)-64
	camera(draw_x,draw_y)

	-- draw bg terrain
	map(lvl_x,lvl_y,0,0,lvl_w,lvl_h,4)
	
	--set draw layering
	--positive layers draw after player
	--layer 0 draws before player, after terrain
	--negative layers draw before terrain
	local pre_draw,post_draw,ui_draw={},{},{}
	foreach(objects,function(obj)
		local draw_grp=(obj.layer==6 and ui_draw) or (obj.layer<0 and pre_draw) or post_draw
		for k,v in ipairs(draw_grp) do
			if obj.layer<=v.layer then
				add(draw_grp,obj,k)
				return
			end
		end
		add(draw_grp,obj)
	end)

	-- draw bg objects
	foreach(pre_draw,draw_object)
	
	-- draw terrain
	map(lvl_x,lvl_y,0,0,lvl_w,lvl_h,2)

	-- draw fg objects
	foreach(post_draw,draw_object)

	-- draw jumpthroughs
	map(lvl_x,lvl_y,0,0,lvl_w,lvl_h,8)

	-- draw ui objects
	foreach(ui_draw,draw_object)

	-- particles
	foreach(particles,draw_particle)

	-- dead particles
	foreach(dead_particles,function(p)
		p.x+=p.dx
		p.y+=p.dy
		p.t-=0.2
		if p.t<=0 then
			del(dead_particles,p)
		end
		rectfill(p.x-p.t,p.y-p.t,p.x+p.t,p.y+p.t,3+8*p.t%2)
	end)

	-- draw level title
	camera()
	if ui_timer>=-30 then
		if ui_timer<0 then
			draw_ui()
		end
		ui_timer-=1
	end
end

function draw_particle(p)
	p.spd=p.spd+0.01
	p.x-=cam_spdx
	p.y+=p.spd-cam_spdy
	p.off+=min(0.05,p.spd/32)
	rectfill(p.x+draw_x,p.y+draw_y,p.x+p.s+draw_x,p.y+p.s+draw_y,p.c)
	if p.y>132 then
		p.x=rnd"128"
		p.y=-16
		p.spd=0.025+rnd"0.5"
	end
	if p.x<-4 then
		p.x=128
	elseif p.x>134 then
		p.x=0
	end
end

function draw_time(x,y)
	rectfill(x,y,x+44,y+6,0)
	?two_digit_str(minutes\60)..":"..two_digit_str(minutes%60)..":"..two_digit_str(seconds_f\30)..":"..two_digit_str(round(seconds_f%30*100/30)),x+1,y+1,7
end

function draw_ui()
	rectfill(24,58,104,70,0)
	local title=lvl_title or lvl_id.."00 m"
	?title,64-#title*2,62,7
	draw_time(4,4)
end
-->8
-- [player class]

player={
	init=function(this)
		this.grace,this.jbuffer=0,0
		this.djump=max_djump
		this.dash_time,this.dash_effect_time=0,0
		this.dash_target_x,this.dash_target_y=0,0
		this.dash_accel_x,this.dash_accel_y=0,0
		this.hitbox=rectangle(1,3,6,5)
		this.spr_off=0
		this.collides=true
		create_hair(this)
		
		this.layer=1
	end,
	update=function(this)
		if pause_player then
			return
		end

		-- horizontal input
		local h_input=btn(➡️) and 1 or btn(⬅️) and -1 or 0

		-- spike collision / bottom death
		if spikes_at(this.left(),this.top(),this.right(),this.bottom(),this.spd.x,this.spd.y) or this.y>lvl_ph then
			kill_player(this)
		end

		-- on ground checks
		local on_ground=this.is_solid(0,1)

		-- landing smoke
		if on_ground and not this.was_on_ground then
			this.init_smoke(0,4)
		end

		-- jump and dash input
		local jump,dash=btn(🅾️) and not this.p_jump,btn(❎) and not this.p_dash
		this.p_jump,this.p_dash=btn(🅾️),btn(❎)

		-- jump buffer
		if jump then
			this.jbuffer=4
		elseif this.jbuffer>0 then
			this.jbuffer-=1
		end

		-- grace frames and dash restoration
		if on_ground then
			this.grace=6
			if this.djump<max_djump then
				psfx"54"
				this.djump=max_djump
			end
		elseif this.grace>0 then
			this.grace-=1
		end

		-- dash effect timer (for dash-triggered events, e.g., berry blocks)
		this.dash_effect_time-=1

		-- dash startup period, accel toward dash target speed
		if this.dash_time>0 then
			this.init_smoke()
			this.dash_time-=1
			this.spd=vector(appr(this.spd.x,this.dash_target_x,this.dash_accel_x),appr(this.spd.y,this.dash_target_y,this.dash_accel_y))
		else
			-- x movement
			local maxrun=1
			local accel=on_ground and 0.6 or 0.4
			local deccel=0.15

			-- set x speed
			this.spd.x=abs(this.spd.x)<=1 and
			appr(this.spd.x,h_input*maxrun,accel) or
			appr(this.spd.x,sign(this.spd.x)*maxrun,deccel)

			-- facing direction
			if this.spd.x~=0 then
				this.flip.x=this.spd.x<0
			end

			-- y movement
			local maxfall=2

			-- wall slide
			if h_input~=0 and this.is_solid(h_input,0) then
				maxfall=0.4
				-- wall slide smoke
				if rnd"10"<2 then
					this.init_smoke(h_input*6)
				end
			end

			-- apply gravity
			if not on_ground then
				this.spd.y=appr(this.spd.y,maxfall,abs(this.spd.y)>0.15 and 0.21 or 0.105)
			end

			-- jump
			if this.jbuffer>0 then
				if this.grace>0 then
					-- normal jump
					psfx"1"
					this.jbuffer=0
					this.grace=0
					this.spd.y=-2
					this.init_smoke(0,4)
				else
					-- wall jump
					local wall_dir=(this.is_solid(-3,0) and -1 or this.is_solid(3,0) and 1 or 0)
					if wall_dir~=0 then
						psfx"2"
						this.jbuffer=0
						this.spd=vector(wall_dir*(-1-maxrun),-2)
						-- wall jump smoke
						this.init_smoke(wall_dir*6)
					end
				end
			end

			-- dash
			local d_full=5
			local d_half=3.5355339059 -- 5 * sqrt(2)

			if this.djump>0 and dash then
				this.init_smoke()
				this.djump-=1
				this.dash_time=4
				has_dashed=true
				this.dash_effect_time=10
				-- vertical input
				local v_input=btn(⬆️) and -1 or btn(⬇️) and 1 or 0
				-- calculate dash speeds
				this.spd=vector(h_input~=0 and
					h_input*(v_input~=0 and d_half or d_full) or
					(v_input~=0 and 0 or this.flip.x and -1 or 1)
				,v_input~=0 and v_input*(h_input~=0 and d_half or d_full) or 0)
				-- effects
				psfx"3"
				freeze=2
				-- dash target speeds and accels
				this.dash_target_x=2*sign(this.spd.x)
				this.dash_target_y=(this.spd.y>=0 and 2 or 1.5)*sign(this.spd.y)
				this.dash_accel_x=this.spd.y==0 and 1.5 or 1.06066017177 -- 1.5 * sqrt()
				this.dash_accel_y=this.spd.x==0 and 1.5 or 1.06066017177
			elseif this.djump<=0 and dash then
				-- failed dash smoke
				psfx"9"
				this.init_smoke()
			end
		end

		-- animation
		this.spr_off+=0.25
		this.spr = not on_ground and (this.is_solid(h_input,0) and 5 or 3) or	-- wall slide or mid air
		btn(⬇️) and 6 or -- crouch
		btn(⬆️) and 7 or -- look up
		this.spd.x~=0 and h_input~=0 and 1+this.spr_off%4 or 1 -- walk or stand

		-- exit level off the top (except summit)
		if this.y<-4 and levels[lvl_id+1] then
			next_level()
		end

		-- was on the ground
		this.was_on_ground=on_ground
	end,

	draw=function(this)
		-- clamp in screen
		local clamped=mid(this.x,-1,lvl_pw-7)
		if this.x~=clamped then
			this.x=clamped
			this.spd.x=0
		end
		-- draw player hair and sprite
		set_hair_color(this.djump)
		draw_hair(this)
		draw_obj_sprite(this)
		pal()
		pal(13, 140, 1)
		pal(4, 128, 1)
		pal(14, 133, 1)
		pal(12, bg_col, 1)
	end
}

function create_hair(obj)
	obj.hair={}
	for i=1,5 do
		add(obj.hair,vector(obj.x,obj.y))
	end
end

function set_hair_color(djump)
	pal(8,djump==1 and 3 or djump==2 and 2+frames\3%2*6 or 13)
end

function draw_hair(obj)
	local last=vector(obj.x+(obj.flip.x and 6 or 2),obj.y+(btn(⬇️) and 4 or 3))
	for i,h in ipairs(obj.hair) do
		h.x+=(last.x-h.x)/1.5
		h.y+=(last.y+0.5-h.y)/1.5
		circfill(h.x,h.y,mid(4-i,1,2),8)
		last=h
	end
end

function kill_player(obj)
	sfx_timer=12
	sfx"0"
	deaths+=1
	destroy_object(obj)
	--dead_particles={}
	for dir=0,0.875,0.125 do
		add(dead_particles,{
			x=obj.x+4,
			y=obj.y+4,
			t=2,
			dx=sin(dir)*3,
			dy=cos(dir)*3
		})
	end
	delay_restart=15
end

player_spawn={
	init=function(this)
		sfx"4"
		this.spr=3
		this.target=this.y
		this.y=min(this.y+48,lvl_ph)
		cam_x,cam_y=mid(this.x+4,64,lvl_pw-64),mid(this.y,64,lvl_ph-64)
		this.spd.y=-4
		this.state=0
		this.delay=0
		create_hair(this)
		this.djump=max_djump
		
		this.layer=1
	end,
	update=function(this)
		-- jumping up
		if this.state==0 and this.y<this.target+16 then
			this.state=1
			this.delay=3
			-- falling
		elseif this.state==1 then
			this.spd.y+=0.5
			if this.spd.y>0 then
				if this.delay>0 then
					-- stall at peak
					this.spd.y=0
					this.delay-=1
				elseif this.y>this.target then
					-- clamp at target y
					this.y=this.target
					this.spd=vector(0,0)
					this.state=2
					this.delay=5
					this.init_smoke(0,4)
					sfx"5"
				end
			end
			-- landing and spawning player object
		elseif this.state==2 then
			this.delay-=1
			this.spr=6
			if this.delay<0 then
				destroy_object(this)
				init_object(player,this.x,this.y)
			end
		end
	end,
	draw= player.draw
}
-->8
-- [objects]

spring={
	init=function(this)
		this.delta=0
		this.dir=this.spr==18 and 0 or this.is_solid(-1,0) and 1 or -1
		this.show=true
		this.layer=-1
	end,
	update=function(this)
		this.delta=this.delta*0.75
		local hit=this.player_here()
		
		if this.show and hit and this.delta<=1 then
			if this.dir==0 then
				hit.move(0,this.y-hit.y-4,1)
				hit.spd.x*=0.2
				hit.spd.y=-3
			else
				hit.move(this.x+this.dir*4-hit.x,0,1)
				hit.spd=vector(this.dir*3,-1.5)
			end
			hit.dash_time=0
			hit.dash_effect_time=0
			hit.djump=max_djump
			this.delta=8
			psfx"8"
			this.init_smoke()
			
			break_fall_floor(this.check(fall_floor,-this.dir,this.dir==0 and 1 or 0))
		end
	end,
	draw=function(this)
		if this.show then
			local delta=min(flr(this.delta),4)
			if this.dir==0 then
				sspr(16,8,8,8,this.x,this.y+delta)
			else
				spr(19,this.dir==-1 and this.x+delta or this.x,this.y,1-delta/8,1,this.dir==1)
			end
		end
end
}

fall_floor={
	init=function(this)
		this.solid_obj=true
		this.state=0
	end,
	update=function(this)
		-- idling
		if this.state==0 then
			for i=0,2 do
				if this.check(player,i-1,-(i%2)) then
					break_fall_floor(this)
				end
			end
		-- shaking
		elseif this.state==1 then
			this.delay-=1
			if this.delay<=0 then
				this.state=2
				this.delay=60--how long it hides for
				this.collideable=false
				set_springs(this,false)
			end
			-- invisible, waiting to reset
		elseif this.state==2 then
			this.delay-=1
			if this.delay<=0 and not this.player_here() then
				psfx"7"
				this.state=0
				this.collideable=true
				this.init_smoke()
				set_springs(this,true)
			end
		end
	end,
	draw=function(this)
		spr(this.state==1 and 26-this.delay/5 or this.state==0 and 23,this.x,this.y) --add an if statement if you use sprite 0 (other stuff also breaks if you do this i think)
	end,
}

function break_fall_floor(obj)
	if obj and obj.state==0 then
		psfx"15"
		obj.state=1
		obj.delay=15--how long until it falls
		obj.init_smoke()
	end
end

function set_springs(obj,state)
	obj.hitbox=rectangle(-2,-2,12,8)
	local springs=obj.check_all(spring,0,0)
	foreach(springs,function(s) s.show=state end)
	obj.hitbox=rectangle(0,0,8,8)
end

on_off_switch={
	init=function(this)
		this.solid_obj=true
		this.hitbox=rectangle(0,0,8,8)
	end,
	update=function(this)
		this.hitbox=rectangle(-1,-1,10,10)
		local hit=this.player_here()
		if hit and hit.dash_effect_time>0 and lvl_on_off_cooldown == 0 then
			switch_on_off()
			hit.spd=vector(sign(hit.spd.x)* 1.5,-1.5)
			hit.dash_time=-1
		end
		this.hitbox=rectangle(0,0,8,8)
	end,
	draw=function(this)
		spr((lvl_on_off and 192 or 193)+(frames<=12 and 2 or 0),this.x,this.y)
	end,
}

function switch_on_off()
	if lvl_on_off_cooldown == 0 then
		set_lvl_on_off = not set_lvl_on_off
		psfx"8"
		lvl_on_off_cooldown = 10
	end
end

on_off_block={
	init=function(this)
		this.solid_obj=true
		this.collideable=this.spr==208 and true or false
	end,
	update=function(this)
		if (this.spr==208 or this.spr==224) and not lvl_on_off then
			this.collideable=this.spr==224
			this.spr=this.spr==208 and 209 or 225
		elseif (this.spr==209 or this.spr==225) and lvl_on_off then
			this.collideable=this.spr==209
			this.spr=this.spr==209 and 208 or 224
		end
	end,
	draw=function(this)
		spr(this.spr,this.x,this.y)
	end,
}

laser_block={
	init=function(this)
		-- type 1=green, 2=red, 3=blue
		this.col_type=flr((this.spr-240)/4)
		this.active=this.col_type~=3
		-- dir 0=up, 1=right, 2=down, 3=left
		this.dir=this.spr%4
		this.inactive_spr=this.spr-12
		this.solid_obj=true
		init_object(laser,this.x,this.y,this.spr).col_type=this.col_type
	end,
	update=function(this)
		this.active=this.col_type==1 or (this.col_type==2 and lvl_on_off) or (this.col_type==3 and not lvl_on_off)
	end,
	draw=function(this)
		spr(this.active and this.spr or this.inactive_spr,this.x,this.y)
	end,
}

laser={
	init=function(this)
		this.layer=-1
		this.col_type=flr((this.spr-240)/4)
		this.active=this.col_type~=3
		this.color=this.col_type==1 and 11 or this.col_type==2 and 8 or 13
		this.dir=this.spr%4
		this.hitbox = make_laser_hitbox(this.dir, 0)
	end,
	update=function(this)
		this.active=this.col_type==1 or (this.col_type==2 and lvl_on_off) or (this.col_type==3 and not lvl_on_off)
		if this.active then
			local hit = this.player_here()
			if hit then kill_player(hit) end
			laser_search(this)
		end
	end,
	draw=function(this)
		if this.active then
			local a, b = this.dir%2==0 and 1 or 0, this.dir%2==1 and 1 or 0
			rect(this.left(),this.top(),this.right(),this.bottom(),this.color)
			rect(this.left()+a,this.top()+b,this.right()-a,this.bottom()-b,7)
		end
	end,
}

function laser_search(obj)
	local dist=0
	while(true) do
		dist=dist+8
		obj.hitbox=make_temp_hitbox(obj.dir, dist)
		if obj.is_solid(0, 0) and not obj.is_ice(0, 0) then break end
	end
	obj.hitbox=make_laser_hitbox(obj.dir, dist)
end

function make_temp_hitbox(dir, dist)
	local sub_dist = dist-8
	if dir==0 then return {x=2, y=-1-sub_dist-8, w=4, h=8}
	elseif dir==1 then return {x=8+sub_dist, y=2, w=8, h=4}
	elseif dir==2 then return {x=2, y=8+sub_dist, w=4, h=8}
	elseif dir==3 then return {x=-1-sub_dist-8, y=2, w=8, h=4} end
end

function make_laser_hitbox(dir, dist)
	if dir==0 then return {x=2, y=-dist, w=4, h=1*dist}
	elseif dir==1 then return {x=8, y=2, w=dist, h=4}
	elseif dir==2 then return {x=2, y=8, w=4, h=dist}
	elseif dir==3 then return {x=-dist, y=2, w=1*dist, h=4} end
end

balloon={
	init=function(this)
		this.offset=rnd()
		this.start=this.y
		this.timer=0
		this.hitbox=rectangle(-1,-1,10,10)
	end,
	update=function(this)
		if this.spr==22 then
			this.offset+=0.01
			this.y=this.start+sin(this.offset)*2
			local hit=this.player_here()
			if hit and hit.djump<max_djump then
				psfx"6"
				this.init_smoke()
				hit.djump=max_djump
				this.spr=0
				this.timer=60
			end
		elseif this.timer>0 then
			this.timer-=1
		else
			psfx"7"
			this.init_smoke()
			this.spr=22
		end
	end,
	draw=function(this)
		if this.spr==22 then
			for i=7,13 do
				pset(this.x+4+sin(this.offset*2+i/10),this.y+i,6)
			end
			draw_obj_sprite(this)
		end
	end
}

smoke={
	init=function(this)
		this.spd=vector(0.3+rnd"0.2",-0.1)
		this.x+=-1+rnd"2"
		this.y+=-1+rnd"2"
		this.flip=vector(rnd()<0.5,rnd()<0.5)
		this.layer=3
	end,
	update=function(this)
		this.spr+=0.2
		if this.spr>=32 then
			destroy_object(this)
		end
	end
}

fruit={
	check_fruit=true,
	init=function(this)
		this.start=this.y
		this.off=0
	end,
	update=function(this)
		check_fruit(this)
		this.off+=0.025
		this.y=this.start+sin(this.off)*2.5
	end
}

fly_fruit={
	check_fruit=true,
	init=function(this)
		this.start=this.y
		this.step=0.5
		this.sfx_delay=8
	end,
	update=function(this)
		--fly away
		if has_dashed then
			if this.sfx_delay>0 then
				this.sfx_delay-=1
				if this.sfx_delay<=0 then
					sfx_timer=20
					sfx"14"
				end
			end
			this.spd.y=appr(this.spd.y,-3.5,0.25)
			if this.y<-16 then
				destroy_object(this)
			end
			-- wait
		else
			this.step+=0.05
			this.spd.y=sin(this.step)*0.5
		end
		-- collect
		check_fruit(this)
	end,
	draw=function(this)
		spr(26,this.x,this.y)
		for ox=-6,6,12 do
			spr((has_dashed or sin(this.step)>=0) and 45 or this.y>this.start and 47 or 46,this.x+ox,this.y-2,1,1,ox==-6)
		end
	end
}

function check_fruit(this)
	local hit=this.player_here()
	if hit then
		hit.djump=max_djump
		sfx_timer=20
		sfx"13"
		got_fruit[this.fruit_id]=true
		init_object(lifeup,this.x,this.y)
		destroy_object(this)
		if time_ticking then
			fruit_count+=1
		end
	end
end

lifeup={
	init=function(this)
		this.spd.y=-0.25
		this.duration=30
		this.flash=0
	end,
	update=function(this)
		this.duration-=1
		if this.duration<=0 then
			destroy_object(this)
		end
	end,
	draw=function(this)
		this.flash+=0.5
		?"1000",this.x-4,this.y-4,7+this.flash%2
	end
}

fake_wall={
	check_fruit=true,
	init=function(this)
		this.solid_obj=true
		this.hitbox=rectangle(0,0,16,16)
	end,
	update=function(this)
		this.hitbox=rectangle(-1,-1,18,18)
		local hit=this.player_here()
		if hit and hit.dash_effect_time>0 then
			hit.spd=vector(sign(hit.spd.x)*-1.5,-1.5)
			hit.dash_time=-1
			for ox=0,8,8 do
				for oy=0,8,8 do
					this.init_smoke(ox,oy)
				end
			end
			init_fruit(this,4,4)
		end
		this.hitbox=rectangle(0,0,16,16)
	end,
	draw=function(this)
		sspr(0,32,8,16,this.x,this.y)
		sspr(0,32,8,16,this.x+8,this.y,8,16,true,true)
	end
}

function init_fruit(this,ox,oy)
	sfx_timer=20
	sfx"16"
	init_object(fruit,this.x+ox,this.y+oy,26).fruit_id=this.fruit_id
	destroy_object(this)
end

key={
	update=function(this)
		this.spr=flr(9.5+sin(frames/30))
		if frames==18 then --if spr==10 and previous spr~=10
			this.flip.x=not this.flip.x
		end
		if this.player_here() then
			sfx"23"
			sfx_timer=10
			destroy_object(this)
			has_key=true
		end
	end
}

chest={
	check_fruit=true,
	init=function(this)
		this.x-=4
		this.start=this.x
		this.timer=20
	end,
	update=function(this)
		if has_key then
			this.timer-=1
			this.x=this.start-1+rnd"3"
			if this.timer<=0 then
				init_fruit(this,0,-4)
			end
		end
	end
}

platform={
	init=function(this)
		this.x-=4
		this.hitbox.w=16
		this.dir=this.spr==11 and -1 or 1
		this.semisolid_obj=true
		
		this.layer=2
	end,
	update=function(this)
		this.spd.x=this.dir*0.65
		--screenwrap
		if this.x<-16 then
			this.x=lvl_pw
		elseif this.x>lvl_pw then
			this.x=-16
		end
	end,
	draw=function(this)
		spr(11,this.x,this.y-1,2,1,this.spr==11 and true or false)
	end
}

message={
	init=function(this)
		this.text="memo to all employees:#the board of directors has#made the decision to move#the clock-in machine to#the roof. this has been done#to prevent the deadly lasers#from hurting our eyes."
		this.hitbox.x+=4
		this.layer=6
	end,
	draw=function(this)
		if this.player_here() then
			for i,s in ipairs(split(this.text,"#")) do
				camera()
				rectfill(7,7*i,120,7*i+6,7)
				?s,64-#s*2,7*i+1,0
				camera(draw_x,draw_y)
			end
		end
	end
}

character={
	init=function(this)
		--break room
		if this.spr==139 then this.text="i would sit in the chairs,#but the tables are honestly#more comfortable."
		elseif this.spr==140 then this.text="y'know, I was gonna put up#a poster, but i think#we have bigger fish to fry."
		elseif this.spr==141 then this.text="diana, can you believe the#board would do this crap?!#and on a friday too!"
		elseif this.spr==142 then this.text="for how much the c.o.o.#loves oranges, you would#think at least one of#these coolers would serve#some orange juice..."
		elseif this.spr==143 then this.text="i gotta say diana, i#never liked how many cameras#this lab has, you feel me?"		
		elseif this.spr==155 then this.text="i smell a berry... the#citrus-fruits-are-berries#kind of berry..."
		--summit
		elseif this.spr==158 then this.text="diana, glad you made it up!#the clock-in machine is just#up ahead." 
		elseif this.spr==159 then this.text="you're not getting overtime#pay just because you took#so long getting up here. we#will, however, install an#elevator over the weekend."
		elseif this.spr==171 then this.text="having the machine up here#is so nice since this is#where the helicopter drops# us off. we directors need#to clock in and out too kid!"
		elseif this.spr==172 then this.text="the silver lining of this#clock-in machine debacle#is that we don't take#fall damage, so getting down#is a pretty simple endeavor."
		elseif this.spr==174 then this.text="i've been hearing about#this 'sun' that seems to be#a deadly laser. someone#tell me how we can make a#deadlier one so i can take#all the credit for the idea!"
		elseif this.spr==175 then this.text="we must unionize diana.#the workers of tachyon labs#must unite at once."
		else this.text=""
		end
		this.hitbox.x-=4
		this.hitbox.w+=8
		this.layer=6
	end,
	update=function(this)
		--handle balcony dialouge changing with gem
		if max_djump == 2 then
			if this.spr==156 then this.text="i can see that you are now#a fan of standing on top of#tables with red hair, cool!"
			elseif this.spr==157 then this.text="well, if those plants#could talk, they'd be very#mad at you right now!" end
		else
			if this.spr==156 then this.text="i can see that you too#are a fan of standing# on top of tables, cool!"
			elseif this.spr==157 then this.text="hey diana, you think these#plants are supposed to be#guarding that chest? i know#it's silly, but it's the#only reason i can think of#as to why there's so many." end
		end
	end,
	draw=function(this)
		if this.player_here() then
			for i,s in ipairs(split(this.text,"#")) do
				camera()
				rectfill(7,7*i,120,7*i+6,7)
				?s,64-#s*2,7*i+1,0
				camera(draw_x,draw_y)
			end
		end
	end
}

big_chest={
	init=function(this)
		this.state=max_djump>1 and 2 or 0
		this.hitbox.w=16
	end,
	update=function(this)
		if this.state==0 then
			local hit=this.check(player,0,8)
			if hit and hit.is_solid(0,1) then
				music(-1,500,7)
				sfx"37"
				pause_player=true
				hit.spd=vector(0,0)
				this.state=1
				this.init_smoke()
				this.init_smoke(8)
				this.timer=60
				this.particles={}
			end
		elseif this.state==1 then
			this.timer-=1
			flash_bg=true
			if this.timer<=45 and #this.particles<50 then
				add(this.particles,{
					x=1+rnd"14",
					y=0,
					h=32+rnd"32",
				spd=8+rnd"8"})
			end
			if this.timer<0 then
				this.state=2
				this.particles={}
				flash_bg,bg_col,cloud_col=false,142,9
				init_object(orb,this.x+4,this.y+4,102)
				pause_player=false
			end
		end
	end,
	draw=function(this)
		if this.state==0 then
			draw_obj_sprite(this)
			spr(96,this.x+8,this.y,1,1,true)
		elseif this.state==1 then
			foreach(this.particles,function(p)
				p.y+=p.spd
				line(this.x+p.x,this.y+8-p.y,this.x+p.x,min(this.y+8-p.y+p.h,this.y+8),7)
			end)
		end
		spr(112,this.x,this.y+8)
		spr(112,this.x+8,this.y+8,1,1,true)
	end
}

orb={
	init=function(this)
		this.spd.y=-4
	end,
	update=function(this)
		this.spd.y=appr(this.spd.y,0,0.5)
		local hit=this.player_here()
		if this.spd.y==0 and hit then
			sfx"51"
			freeze=10
			destroy_object(this)
			max_djump=2
			hit.djump=2
		end
	end,
	draw=function(this)
		draw_obj_sprite(this)
		for i=0,0.875,0.125 do
			circfill(this.x+4+cos(frames/30+i)*8,this.y+4+sin(frames/30+i)*8,1,7)
		end
	end
}

flag={
	init=function(this)
		this.x+=5
	end,
	update=function(this)
		if not showdebug and not this.show and this.player_here() then
			sfx"55"
			sfx_timer,this.show,time_ticking=30,true,false
		end
	end,
	draw=function(this)
		spr(118+frames/5%3,this.x,this.y)
		if this.show then
			camera()
			rectfill(32,2,96,31,0)
			spr(26,49,6)
			?"x"..two_digit_str(fruit_count).."/15",58,9,7
			draw_time(43,16)
			?"deaths:"..two_digit_str(deaths),48,24,7
			camera(draw_x,draw_y)
		end
	end
}

-- [object class]

function init_object(type,x,y,tile)
	--generate and check berry id
	local id=x..","..y..","..lvl_id
	if type.check_fruit and got_fruit[id] then
		return
	end

	local obj={
		type=type,
		collideable=true,
		--collides=false,
		spr=tile,
		flip=vector(),--false,false
		x=x,
		y=y,
		hitbox=rectangle(0,0,8,8),
		spd=vector(0,0),
		rem=vector(0,0),
		layer=0,
		
		fruit_id=id,
	}

	function obj.left() return obj.x+obj.hitbox.x end
	function obj.right() return obj.left()+obj.hitbox.w-1 end
	function obj.top() return obj.y+obj.hitbox.y end
	function obj.bottom() return obj.top()+obj.hitbox.h-1 end

	function obj.is_solid(ox,oy)
		for o in all(objects) do
			if o!=obj and (o.solid_obj or o.semisolid_obj and not obj.objcollide(o,ox,0) and oy>0) and obj.objcollide(o,ox,oy) then
				return true
			end
		end
		return oy>0 and not obj.is_flag(ox,0,3) and obj.is_flag(ox,oy,3) or -- jumpthrough or
		obj.is_flag(ox,oy,0) -- solid terrain
	end

	function obj.is_ice(ox,oy)
		return obj.is_flag(ox,oy,4)
	end

	function obj.is_flag(ox,oy,flag)
		for i=max(0,(obj.left()+ox)\8),min(lvl_w-1,(obj.right()+ox)/8) do
			for j=max(0,(obj.top()+oy)\8),min(lvl_h-1,(obj.bottom()+oy)/8) do
				if fget(tile_at(i,j),flag) then
					return true
				end
			end
		end
	end

	function obj.objcollide(other,ox,oy)
		return other.collideable and
		other.right()>=obj.left()+ox and
		other.bottom()>=obj.top()+oy and
		other.left()<=obj.right()+ox and
		other.top()<=obj.bottom()+oy
	end

	--returns first object of type colliding with obj
	function obj.check(type,ox,oy)
		for other in all(objects) do
			if other and other.type==type and other~=obj and obj.objcollide(other,ox,oy) then
				return other
			end
		end
	end
	
	--returns all objects of type colliding with obj
	function obj.check_all(type,ox,oy)
		local tbl={}
		for other in all(objects) do
			if other and other.type==type and other~=obj and obj.objcollide(other,ox,oy) then
				add(tbl,other)
			end
		end
		
		if #tbl>0 then return tbl end
	end

	function obj.player_here()
		return obj.check(player,0,0)
	end

	function obj.move(ox,oy,start)
		for axis in all{"x","y"} do
			obj.rem[axis]+=axis=="x" and ox or oy
			local amt=round(obj.rem[axis])
			obj.rem[axis]-=amt
			local upmoving=axis=="y" and amt<0
			local riding=not obj.player_here() and obj.check(player,0,upmoving and amt or -1)
			local movamt
			if obj.collides then
				local step=sign(amt)
				local d=axis=="x" and step or 0
				local p=obj[axis]
				for i=start,abs(amt) do
					if not obj.is_solid(d,step-d) then
						obj[axis]+=step
					else
						obj.spd[axis],obj.rem[axis]=0,0
						break
					end
				end
				movamt=obj[axis]-p --save how many px moved to use later for solids
			else
				movamt=amt
				if (obj.solid_obj or obj.semisolid_obj) and upmoving and riding then
					movamt+=obj.top()-riding.bottom()-1
					local hamt=round(riding.spd.y+riding.rem.y)
					hamt+=sign(hamt)
					if movamt<hamt then
						riding.spd.y=max(riding.spd.y,0)
					else
						movamt=0
					end
				end
				obj[axis]+=amt
			end
			if (obj.solid_obj or obj.semisolid_obj) and obj.collideable then
				obj.collideable=false
				local hit=obj.player_here()
				if hit and obj.solid_obj then
					hit.move(axis=="x" and (amt>0 and obj.right()+1-hit.left() or amt<0 and obj.left()-hit.right()-1) or 0,
									axis=="y" and (amt>0 and obj.bottom()+1-hit.top() or amt<0 and obj.top()-hit.bottom()-1) or 0,
									1)
					if obj.player_here() then
						kill_player(hit)
					end
				elseif riding then
					riding.move(axis=="x" and movamt or 0, axis=="y" and movamt or 0,1)
				end
				obj.collideable=true
			end
		end
	end

	function obj.init_smoke(ox,oy)
		init_object(smoke,obj.x+(ox or 0),obj.y+(oy or 0),29)
	end

	add(objects,obj);

	(obj.type.init or stat)(obj)

	return obj
end

function destroy_object(obj)
	del(objects,obj)
end

function move_camera(obj)
	cam_spdx=cam_gain*(4+obj.x-cam_x)
	cam_spdy=cam_gain*(4+obj.y-cam_y)

	cam_x+=cam_spdx
	cam_y+=cam_spdy

	--clamp camera to level boundaries
	local clamped=mid(cam_x,64,lvl_pw-64)
	if cam_x~=clamped then
		cam_spdx=0
		cam_x=clamped
	end
	clamped=mid(cam_y,64,lvl_ph-64)
	if cam_y~=clamped then
		cam_spdy=0
		cam_y=clamped
	end
end

function draw_object(obj)
	(obj.type.draw or draw_obj_sprite)(obj)
end

function draw_obj_sprite(obj)
	spr(obj.spr,obj.x,obj.y,1,1,obj.flip.x,obj.flip.y)
end
-->8
-- [level loading]

function next_level()
	local next_lvl=lvl_id+1

	--check for music trigger
	if music_switches[next_lvl] then
		music(music_switches[next_lvl],500,7)
	end

	load_level(next_lvl)
end

function load_level(id)
	has_dashed,has_key= false

	--remove existing objects
	foreach(objects,destroy_object)

	--reset camera speed
	cam_spdx,cam_spdy=0,0

	local diff_level=lvl_id~=id

	--set level index
	lvl_id=id

	--set level globals
	local tbl=split(levels[lvl_id])
	for i=1,4 do
		_ENV[split"lvl_x,lvl_y,lvl_w,lvl_h"[i]]=tbl[i]*16
	end
	lvl_title=tbl[5]
	lvl_pw,lvl_ph=lvl_w*8,lvl_h*8

	--set on/off state
	set_lvl_on_off=true
	lvl_on_off=true
	lvl_on_off_cooldown=0

	--level title setup
	ui_timer=5

	--reload map
	if diff_level then
		reload()
		--check for mapdata strings
		if mapdata[lvl_id] then
			replace_mapdata(lvl_x,lvl_y,lvl_w,lvl_h,mapdata[lvl_id])
		end
	end

	-- entities
	for tx=0,lvl_w-1 do
		for ty=0,lvl_h-1 do
			local tile=tile_at(tx,ty)
			if tiles[tile] then
				init_object(tiles[tile],tx*8,ty*8,tile)
			end
		end
	end

	-- visuals
	if id > 24 then bg_col,cloud_col=142,9 end
end

--replace mapdata with hex
function replace_mapdata(x,y,w,h,data)
	for i=1,#data,2 do
		mset(x+i\2%w,y+i\2\w,"0x"..sub(data,i,i+1))
	end
end
-->8
-- [metadata]

--@begin
--level table
--"x,y,w,h,title"
levels={
	-- introduction to lasers
	"0,0,1,1,focused photons", --[1]
	"0,0,1,1,thread the needle", --[2]
	"0,0,1,1,matrix", --[3] orange
	"0,0,1,2,multi thread", --[4]
	"0,0,1,1,watch your step", --[5] orange
	"0,0,2,1,limbo", --[6]

	-- introduction to on/off blocks
	"0,0,1,1,have you tried...", --[7]
	"0,0,1,1,server rack", --[8]
	"0,0,1,1,timeout error", --[9] orange
	"0,0,1,1,tic tac toe", --[10] orange
	"0,0,1,1,low level", --[11]
	"0,0,1,1,stroll or struggle", --[12] orange

	--old site-type level
	"0,0,2,1,break room", --[13] orange

	-- combinations of lasers and on/off blocks
	"0,0,1,1,security system", --[14] orange
	"0,0,1,1,tunneling", --[15] orange

	-- introduction to on/off lasers
	"0,0,2,1,light swtich", --[16]
	"0,0,1,1,bit locker", --[17] orange
	"0,0,1,1,are you sure you...", --[18]
	"0,0,1,1,not operator", --[19]
	"0,0,4,1,loading screen", --[20]
	"0,0,1,2,++>++[<+>-]", --[21]
	
	-- combinations of on/off lasers and blocks
	"0,0,1,2,4 factor auth", --[22]
	"0,0,1,1,cross section", --[23] orange

	--gem room
	"0,0,2,1,balcony", --[24]

	--gem levels
	"0,0,1,2,determinant", --[25] orange
	"1,0,2,2,lattice", --[26]
	"3,0,1,1,fiber optic", --[27] orange
	"4,0,1,2,sha-256", --[28] orange
	"0,0,4,1,2 way cache", --[29]
	"0,0,1,3,rgb", --[30] orange
	"0,0,2,3,tachyon", --orange

	--summit
	"2,0,3,1,roof"
}

--mapdata string table
--assigned levels will load from here instead of the map
mapdata={
	[1] = "252600000031d825252525252525252525260000000031323232d848252525254826000000002a282900313232d825252526003a3900002800003e000031d825252628102900002800000000003d244825262a28000000280000003a3900242525260d0e0e0e0e280000002a38282425252600000000002800000000282924252526000000003a283900f70d0e0f242532333c00002828282839000000002425000000000028002a282800000000242500000000002800002a28001c2122c825000000003a2800120028392c242525253f01003a2821222222222222c82548252222222222c82525252525252525252525252525252525252525482525252525", -- focused photons
	[2] = "252525252525482525252600000024252525d9323232323232f633000000242525d933002a2828293e000000003d24252526000000282800000000000000242525260000002828000000000000002425252600000f21232b000000000e0f2425252639000031332b003a3900003a24252526282828292a2828292a28282824252526282828393a2828393a282828242525262900002a29003b21232b002a242525263c00000000003b31332b0000242525260000000000000028280000002448252600010000000000282800003f242525c92222231100003a2828390021c82525254825c922f4222222222222c8252525252525252525252525252548252525", -- thread the needle
	[3] = "d932323232323232f6332900002a31d826290000000000000000000000002a24260000010000000000000000000000242628102123282827452828212310282426282831332828376528383133282824263c0000000000000000003e0000002426000000000000000000000000000024f528282123282940002a2821232838f72610283133283900003a283133282824260000003e0000000000000000003d24260000000000000000000000000000242628282123102872742828f7232828242628383133282834362828313338282426000000000000003e000000001c002426393f000000000000000000002c3a24c92222222222222222222222222222c8", -- matrix
	[4] = "2548252525260000000024254825252525d9323232330000160031323232d825252600003e00000000000000003d2425252639003900000000000000000024252526282828751300000000001c00242525c5353600000000000000002c3a24484826382900000000002a390034d6c82525263c000000000000162828282425252526000000000000003a290034c6d825252639003900000000000000002a24252526282828751300000000000000242525c535360000000000000000003a24252526102900000000002a390034d6c825252600000000000000162828282425252526000000000000003a290034c6d8252526000000000000000000003e2a24252526000000000000000000000000242525260000000000000000003a003a2425252600000000000000137528282824252526393f00000000000000003435c44825c9d736003a2900000000002a3824252525262828281600000000000000242525d9c736002a390000000000003d24252526293e0000000000000000000024252526000000000000000000000000242525260000000000000000003a003a242525263c000000000000137528282824252526000000000000000000003435c4252526000000000000000000002a102425482600000000000001000000000024482526000000f4d62222d7f4000000242525260000002a24252526290000002425", -- multi thread
	[5] = "25260000002425252525482525252525252600000031323232323232323232d825263c0000452b282900003e000017f72526000000652b2800000000000017f725260000000000280042442b000017f725c9230000003a280062642b000017f74825c9222222222222d7362b000021c82525d93232323232323300000000242525d933003e0028292a280000000024482526000000002a393a290000000024252526000100000000000000000012242525260d0ef5751717171775f70e0f242525260000000000000000000000002425252639000000001a00000000003a24254826283900000000000000003a28242525262828390000000000003a28282425", -- watch your step
	[6] = "25252548252525252525482525482525252525482525252525252600002a242525252525d9323232323232d825252548d9323232323232d825482639000024252548d932330000383800003132d8d932330000102800003132d8262a39002425252526003e0000282800003e003133003e0000281000003e002426002a39244825d93300000000383800000000000000000000102800000000313339002a2425482600000000002a29000000000000000000002a290000000000452a3900242525263c0000000000000000000000000000000000000000001c0055002a39242525260000000000010000000000000000000000000000003f2c3f6539002a24254826000000f50d0e0e0e0e0e0e0e0e0e0e0e0e0e0e0e0e0e0e0f202a3900244825260000003e00000000000000000000000000000000000000003e002a392425d9330000000000000000000000000000000000001100000000000000002a31d83300000000000000000000212300000000002122230000000000000000003d3100000000000000000000123133000000000031323300000012120000000000000000000000000000000020282900000c00002a2829000000343600000000000c000000000000000000002a2800000000000000280000000028290000000000000000000000000000000000280000000000000028000000002800000000000000", -- limbo
	[7] = "25260000002425254825252525482525252600000031323232323232d825252525263c00003e00d0e0003e0031d8252525260028283900d0e0003a28c031d82525260028282839d0e03a2828280024482526002a282828d0e02828282900242525260d0e2a28282123282829010024252526d0d0d0d021c8c923d0d0d0d024252526d0d0d0d031d8d933d0d0d0d02425252600003a28283133282839003d24252526003a282828e0e02828283900242525260028282829e0e02a28282800242525c923c0282900e0e0002a28c021c8254825c923000000e0e000000021c82548252525c92222222222222222c825252525252525482525252525252525252525", -- have you tried...
	[8] = "2526d0d0d0d0d0d0d02425252525482525260000000000000031323232d8252525263900000000000028291b1b31d82525260d0e0000000000280000002a242525261300000000000000000000002425252600000000000000111111c0c024252526e0e0e0e0e0e0e034353535d6c82525263c00000000000028291b1b31d825482600000000000000280000002a2425252600003b3435362b0000000000244825260000001b1b1b00111111000024252526d0d0d0d0d0d0d0343536c0c024252526000000000000001b1b1b002a2425252600000001000000000000000024252526e0e0d0d0d00000000000000024252526e0e02122231300e0e0e0e0e02425", -- server rack
	[9] = "25252525482526d0d0d0d024252525252525d932323233d0d0d0d03132d8252525d933d0d0d03e00000000282931d8484826d0d0d0d0000000003a28000024252526d0d0d0d000000000002a001c24252526d0d0d0d0000100000000002c242525c9222222222222231717171721c8252525252525252525263c00000024252525254825252525d9330000000031d8252525252548252526c02a676829c024252525252525252526c03a292a39c0242525482525252525c9222311112122c82525d93232323232d848c92222c8252525d9332829002a2831d825252525482525263e28002d00283e2425252525252548263a2867586828392425482525252525", -- timeout error
	[10] = "25d93232323232323232330000002425d933c000003e00000000e000000031d826c03a39000000292a00e0003a39002426002a29000000393a00e0002a291c2426000000000000000000e00000002c2426e0e0e0e020d0d0d0d020727373742426000000d000e00000003e000000002426c00000d00000e000000000292ac024260000d000000000e0000000393ac02426d0d0000000000000e000000000002426e0e0e0e000d0d0d0d02072737374242600000000d000000000e00000003d2426003a3900d000292a00e0001a00002426002a2900d000393a00e00000003f24c923000100d000c0c000e000000021c825c9222222222222222222222222c848", -- tic tac toe
	[11] = "25252548d93233d0d0d03132d82525482525d93233d0d0d0d0d0d0d03132d825254826283e000000000000002838242525d9332800000000001c000038282425252628100000003f012c00002821c8252526282900003d212223424421c8482525260000000000313233626431d8252525260000000000d0d00000003e31d82525260000160000d0d00000160000242548262839000000d0d00000003a282425252628282839111111113a282828242525262a28282821353523282828292425252600002a2837c0c0372829000024252526000000003e0000000000003d24482526000000000016000000000000242525260000000000000000000000002425", -- low level
	[12] = "252628292a282425254825252525252525262900002a3132323232323232d82525263c0000002829001b3e00002a31d82526000000002800000000002d00c0242526000000002811000000000000c0242526e0e0e0e03436e0e0d0d0d0d021c8252600000000290000e00000003d2425252600000000000000e00000000024252526000000110000001100000000244848262b0000272b0000272b000000242525262b0000372b003b372b003f00242525262b00001b0000001b00000e0f31d825262b0000000000000000000000c02425262b013a3900171717003a3900c02425c92222232900000000002a212222c825254825260000000000000024254825", -- stroll or struggle
	[13] = "2525252629000000002a24482525252525252525482629000000002a2425252525254826003f0000003d24252525d93232d8252525263c0000008f0024482525252525260d0e0000003a31d82548264000244825d933390000000e0f2425252525252526000000003a290031323233000031323233002a390000000024252525252548268b00003a290000003e003e00003e003e0000002a390000ad2448252525252526bfbc3a29000000000000000000000000000000002a39bbbd242525254825d9c7360d0e0e000000000000000000000000000000000e0e0f34c6d825483232333c0000000000000000001c004647001c0000000000000000003d313232292a0000000000ad000000008c2c005657002c008d000000000000000000292a393a00000000bdbfbc00000e0f3435353535360d0e0000bbbdbf00000000393a28280000003a3435363900003a1000000000103900003a3435363900000028282829000000380000003800002829000000002a28000038000000380000002a280000000000380000003800001000ad00ad000010000038001c0038000000ad0000bdbfbc3f38000100383f0028bbbdbebebfbc28008e383f2c3f3800bbbdbf9b22222222222222222222222222222222222222222222222222222222222222222525482525482525482525482525482525482525482525482525482525482525", -- break room
	[14] = "25d93300000031d825254825252525252526280000000031323232323232d825252629000000003e2a282829002a2448482600000000000000102800080024252526000000000000002a2867586824252526d0d0d0d0e000000028212222c82525f500000000e000000021c82525482525f500000000e000000024252525252525f500000000e000000024254825252548f500000000e000000031d8252525252526d0d0d0d0e00000003e313232d82525263c000000e0000000002a28c02425252600000000e0000000000028c02425252639011400e0121212003a28c0242525c9222222222222222222222222c82525252525252525252525252525482525", -- security system
	[15] = "25d9323232f632323232f629002a2425d933c0c00000003e00e0e000003d31d8262b0000000000000000000000000024262b0000000000000000000000003a24262b000000d000000000110000002a24262b000000d0d0d0d0d0202b00000024260000000000003a3900e0000000e024263c0000000000202900e0000000e024260000000000001b000000000000e0242639000011000000000000000100e024262900003436d0d0d0d0d0d0d0d07524260000000000000000003a2828283924260000000000000000172829002a282426110000000000000000280008002824c9233f00e0e00000140028675868f4c848c9222222f422222222f4222222c848", --tunneling
	[16] = "252525252525252525252525252525252525252525252525252600000000242525254825d9323232d82525d9323232d82548d9323232d8482526000000002425252525252628282824252526282828242525262828282425252600000000242548d93232332810283132fa332838283132fe332810283132fa330000000024482526003e002a2829000000002a2829003e00002a28293e0000000000003d2425252600000000c000000000003bc000000000003bc00000000000000000002425252600000000c000000000003bc000000000003bc00000000000000000002425252600000000280000000000001b0000000000001b0000000000000e0e0f242525263c00000038000000000000000000000000000000001c0000000000002425252600000000280000000000000000000000000000003f2c000000000000242525260000000028000000000000000000000000003b212222230000000000242548260d0e0e0038000000000000001200000000003b242525260000000000242525260000000028000000000000212300000000003b244825260000000000242525263f01000028675858585858242668283900003b242525260000000000242525c92222222222222222222222c8c9222222222222c8252526675800000024252525252525252525252548252525252525252548252525252628280000002425", -- light switch
	[17] = "252548252525254825252639003a242525d9323232d8d93232d826281028244825263c0000e533c0c031e429002a24252526000014302900002a3000080024252526000e0f30000000003039003a24254826000000306758586830283828242525260000003728292a283729002a244825fd000000170000000017000000fb2525fd000000170000000017000000fb2525fd000000170000000017000000fb2548fd39000017000000001700003afb2525262a3900000000000000003a2924252526002a390000000000003a293d2425252600002a39000000003a290000242525260001002a3912123a2900000024482526171700002a212329000000002425", -- bit locker
	[18] = "2526000000242525252525254825252525260000003132fafe323232d825252525260000001b1b00001b1b1b31d8252525263c282839000000003a28c031d8482526002828283900003a2828281b24252526002a282828393a2828282901242525260d0e2a28283436282829000f242525262b00002a4253534429000000fb2525262b00003a6253536439000000fb2525262b003a28286264282839003b242548262b3a282828292a282828393b242525262b2828282900002a2828283b244825c923c02829000000002a28c021c8252525c923111111000011111121c82525252525c9222222fcfc222222c848252525482525252525252525252525252525", -- are you sure you...
	[19] = "252629002a31d825254825252525482525260000003ee532323232d82525252548263c00000037c0c0c0c0242525254825fd000000002829000000242525252525fd0000003a2839000000244825252525c92222222222232b003b242525252525252548252525262b003b313232d84825252525254825262b0000003e00242548252525252525262b0000000000242525252525252548262b120000003f242525d93232323232c73535360d0e0f2425482600002a2828282828f7000000244825fd0000002828282828c0000000242525fd00013a2828c0282839000000ff2548c9222222222222222222222222c82525252525254825252525482525252525", --not operator
	[20] = "252525482525252525254825252525482525252525252525252525482525252525252525254825252525252525254825252525252525252525d933392a3924252525252525d932323232323232323232fa3232323232323232323232fe3232323232323232d8d932fa3232323232323232323232fe3232323233392a392a2425252525d93233003e000000000000c02a2829003e003e000000c0c02a28003e0000c0c0000024262a2829003e0000c000003e002a2829003e00452a392a3924252548d933003e0000000000000000000028000000000000000000000028000000000000003d242600280000000000000000000000280000000055392a392a2425252526390000000000110000000000002829000000001713000000002900000000000000003133002800000000000000000000002829000000552a392a39242525d933283900000000273c00000000002800000000000000000000000000000000000000001b1b002800003b270d0e0f27000000280000000055002a392a242525262810290000003d300000000000122800000000001713000000002a28281028212328290000002a00003b300011003700002a28000000006500002a392425252629000000000000300000001717172829000000000000000000000028282828313338001600000000003b30002000000000002829000000000000002a2448252600000000000068306700000000002800000000001713000039003a290011111b1b2a39003a000000003b30001b00000000002800000000000000003d24252526000000000000383028000000000028000000000000000000282829003b21230000002a2810000000003b370000000000002a280000000000000000002425482600010000000028373800000000002a000000000000000000281000003b313300160000282800000000001b3435362b0000002800000000000000123f2425d9330d0e0e0e000038282800000000000000000000000000000028280000001b1b0000000010280000000000002a28290000000029000000000034d62222c82533000000000000002a2829000000000000000000000000000000382800000000000000000028280000000000003a28390000000000000000000000313232323200000c000000000000280000000000000000000000000000003a282800000c00000000000028383900000000002810280000000000000000000000002a2828280000000000000000003800000000000011000000000000000038282811000000000000000028282811000000002a2829000000001100000000000000002838280000000000000000002800000000000020000000000000000028281020000000000000000028282820000000003a283900000000200000000000000000282828", --loading screen
	[21] = "25263838242548252525252548252525482628282425d9323232323232d825252526292a313233003e00003e0031d825252600004244000000000000003d2448252600005254000000000000000024252526000062640001003a2828390024252526676834360d0e0ef91717ff0f24254826292a42440000002a2828290031d82526000052540000000000000000c0242526000062643f3a28283900000021c82526676834360df91717ff0e0e0f24482526292a4244002a28282900000031d82526000052540000000000000000c02425260000626400003a282839000021c82526676834360d0ef91717fb0e0f24252526292a424400002a282829000031d84826000052540000000000000000c0242526000062643f3a28283900000021c82526676834360dfd1717fb0e0e0f24252526292a4244002a28282900000031d82526000052540000000000000000c0242526000062643f00003a2828390021c82526676834360d0e0ef51717ff0f24482526292a42440000002a2828290031d84826000052540000000000000000c024252600006264003a28282839000021c82526676834360df5171717f70e0f2425252600000000002a282828290000244825260000000000000000001c0000242525c92300000000000000002c3f21c8252548c922222222222222222222c8252525252525482525252548252525254825", --++>++[<+>-]
	[22] = "2548d93300000031d82548252525252525d93328001600283132323232d825482526002a67586829003e003e0031d82525fd00002a282900000000000000242548263c000000000000000000000031d82526000000000000001600000000c0242526000000000000000000000000c02425261111111111d0d0d01100000021c825c9222222222300003b270000d0244848d9323232323300003b37000000242525260000002a28000000e0000000fb25d9330000000028000000e0000000242526c00000003a28390000e0000000242526c00000002a28290000000000002448c923000000002800000000000000242525261300000028000011110000002425252600000000280013212367586824482526000000002800003133281028242525fd0000000028000000d000002a2425d9330000003a28390000d0000000242526c00000002a28290000d0000000244826c000000000000000000000003d2425c92300000000000000000000000024252526000000000011110000000000242525260000160000212367585858682425252600000000003133283828382824252526393a39000000e0000000002afb252526282828000000e0000000000031d82526292a29000000e00000160000c0242526000000000000000000000000c024252600000100000000000000000021c8252600d0d0d000000000000000002425", --4 factor auth
	[23] = "252548260000002425252548252525252525d93300000031fe32323232d8252548d933000000002a283e00c0c031d8252526c0000000000028000000000024252526c0000000000038000000003d244825260d0e0e0000002800000000002425252600000000001128390000000024252526390011003a4243442b000013242525f928287528285253542b00001324252526290000002a6263642b0000132425482600010000001b1b1b003a281024252526d0d0d000000000003a282900244825260008d000000000002829143f242525260000d03f0000110010c0c021c82525c92222222222222222222222c8252525252525252525252525252525252525", --cross section
	[24] = "25252525252525252525252525260000000000000000d000000000c02b00000025252525d93232323232323232330000000000000000d000000000c02b0000002525d93233003e003e003e0042440000000000000000d000000000c02b000000252526003e00000000000000626400000000000000000000000000e00000000025d9332839000000003a2828212300000000000000000000000000e000000000252628281028393a28102828313300000000000000001100000000e000000000252600002a382828382900004244000000000000003bc000000000e00000000025263c00002a2828290000006264000000000000003bc000000000e00000000025260000000000000000003a3436390000000000003bc0000000000000000000482600000000000000000028292a280000000000003bc00000000000000000002526000000000000000000280000280000000000000000000000000000000000252600ad01001c003f9c002800002800000000000000000060000000000000002526bbbdbf002c00bdbfbc28009d28003f3f3f003f003f000000003f0000000025c92222222222222222222222222222222222222222d73535360d0e00000000482525252548252525254825252525482525252525d9330000000000000000002525252525252525252525252525252525252525252600000000000000000000", --balcony
	[25] = "6264000000000000000000000000003f212328393a1038393a2810393a38fb23242638292a2838292a3828292a10313331333c00000000000000000000003e0042440000000000001111000000000000626400000000003b21232b0000000000212339000000003b31332b0000000000313328390000003a282839000011000042442a2821232838282810282123000062643a1031f528282838282831330000212328291b1b0000000000001b1b0000313329000000000000000000000000004244000011110000400000000000000062640000c0c02b00000000000000000021232828c0c02b0000000000003f00003133282828102828393a2838212300004244002a3828282828282828313300006264003a2829002a10282900283e0000212222232900003bf4232b0028390000313232f50000003b31332b002a28000042440028000000001b1b00000028000062643a10000000000000000000283900212328290000001111003a28284244003133290000003b2123282810286264004244000000003b313328382900000000626400000000001b1b282800000000002123103900000000003828391100000031332a3839000000002a282821f400004244002a283900000000102831330000626400002a283901003a28293e00000021232828281034353536290000000000313329002a2829000000000000000000", --determinant
	[26] = "626400000000000000000000003b2122232b0000000000000000000000282800212300000000000000000000003b3132332b0000000000000000000000f7230031333c000000171700000000000028282900001111000000000000003d31f60042440000000017280000000000002a2800003bc0c02b000000000000003e0000626400000000172839000000000000282900000000000000000000000000000021232828282828282800000000000028000000000000000016000000000000003133282828282828281111110000002a000000000000000000000000000000004244002a28282829002122232b000000000000000000001111110000000000006264000028282800132425262b0000000000000000003b2122232b00000000002122222328282839003132332b0000000000000000003b2425262b001600000024252526282828282828293e000000000000000000003b3132332b000000000024254826282829000000000000000000000000000000002a2829000000000000313232330000000000001600000000000000000000000000280000000000000042442b3e000000000000000000001111110000000000003a283900000000111162642b000000000000000000003b4243442b000000000f3435360d00003a212321232b000000000000000000003b5253542b0000000000000000003a2828ff2631332b000000000011111100003b6263642b00000000000000000000003d313342442b000000003bc0c0c02b00001b1b1b000000000000000000000000001b1b62642b000000003a28283828283900000000000000000000000000000000000021232b0000000028290000002a2800000000000000000000000000001c00000031332b0000000028000011000028000000000000000000000000003f2c3f000042442b0000003a28003b2713002839000000000000212300003b21222223000062642b0000002828003b3013002810000000000000242639003b3132d826000021232b0000001028003b3013002828000000000000242628382838282426000031332b0000002a28003b3713002829000000000000242628281028282426000042442b000000002800001b000028000000000000002426382828283831e4000062642b0000000028390000003a280000000000000024262828102828c030000021232b000000002a2828282828290039000000000031332838283828c037000024262b0001003f00283828382800002800000000001b1b2a281028291b1b000024c9222235360d0e2828282828003a28000000000000000028282800000000002425d9330000000028283828283b21f8232b0000000000002810280000000000313233000000000028282828283b3132332b0000000000002828280000000000", --lattice
	[27] = "2123000000000000000000000000fb362426675858680067585858000000d02a2426281028293a28102829000000d01a313300002a112900002a11000000d03a424400003bfd0000003b7500003b21236264000000e0000000003e00003b242621233c0000e0000000000000003b31332426000000e000000000000000001b1b2426390000110000000011000000e000242638003b200000003bfb390000e0002426290000e00000000030280000e0003133000000e00000003d30283900e000424400000000000000003038283911006264000000000000010030282828c02b21231200000000d0d0d030281028c02b31c7360000000000001337102838c02b", --fiber optic
	[28] = "21233c000000000000000000000011113133000000000000000000000000ff2342440000000000000000005868283133626400390000390011003a2829001b1b2123282828282828c028282900000000313329000000002ac02900000000000028290000000c00000000000000000c00111100000000000011000000000011112123283900000000753900390000fb232426282828282828f628282828283133e533002a00112a00000000002a00c0c030c0000000202b00000011000000000030c00014001b0000003b202b0000080031360d0e0000000000001b000000000028290b00000000001100000b000000001111000000000000200000000000111121230039000039003e0000000000ff2331332828282828282828282828282426424400000000000000002a00002a31336264000000000000111100000000c0c021233c000000003b21232b0000000000313300000000003b31332b000000000028290000000c00001b1b000000000c00111100000000000000000000000011112123000000003900000000390000fb23e533282828282828282828282828313330c02828290000110029000000001b1b30c0282800003b202b00000000000000d52328290000001b0000000000010000313300000000000000000000d0d0d00028290b00000000000000000b0000000000000000000000000000000000000000", --sha-256
	[29] = "2526003a28292425482525252548252525252525d93232d825482525d93232d825252525252525482525d93232d825482526000000000000000000000000000025263a28293a313232323232323232fa3232323233c0c031323232fa33c0c031d848d932323232fa323233c0c031d82525260000000000000000000000000000252628293a284244002a2829003e000000003e0028000028003e00e00000002824252628003e0000003e0000000031d8482600000000000000000000000000004826293a2829525400002800000000000000000028393a28000000e00000003831323338000000000000000000000031d826000000000000000000000000000025263a28293a52540000c00000000000000000002a282829000000e0000000281b1b1b2800000000000000000000000024260000000000000000000000000000252628293a2862640000000000000000000000000028283f000000e0000000380016003800000000003f00000000003d24263c000000000000000000000000002526293a282921233c00000000001111000000000f34360d0000000000000028000000280000000000200d0e000000002426000000000000000000000000000025263a28293a24fd0000000000007274000000000072740000000000000000286758682800000000002800000000003a31333900000000000000000000000000252628293a283133000000000000df363a28382828343628390000000000002a28102829000000000028000000000028292a28000000000000000000000000004826293a2829003e00000000003d30c028282829003e002a28390000000000002a282900000000003a280000000000280000280000000000000000000000000025263a282900000000000000000030c010282900000000002a28390000000000002800000011113a28280000000000280000280000000000000000000000000025262829000000000000ad001c00d5232829000000000000002a2839110000001128000000c0272828290000000000280000280000000000000000000000000025c9222300000000bbbdbf002c3f242629000000e0e0e0e000002a2827d0d0d02729000000c030290000000000000028000028003f0000010000000000000000252525c922222222222222222222c82611111111111111111111111130111111301111111121d41111111111111121222222222222d73535360d0e0000000000254825252525252525482525252525c9222222222222222222222222e6222222e622222222c8c922222222222222c82525482525d9330000000000000000000025252525482525252525252525482525252525252548252525252525482525252548252525482525252525252525482525252548260000000000000000000000", --2 way cache
	[30] = "25252525252628292a282425482525252548d932323310282810313232d8252525d933003e0028292a28003e0031d82525263e000000102828100000003e242525260000000028292a28000000002425482600001c002a2828290000003d244825263f002c3f3a292a3900000000242525c922222223280014280000000024252525252525c9222222230d0e00002425252525482525d93232e40000000024252525d932323233c0c03739000000242525d9330000003e00002829000000242525263e0000000000002800000000242525260000000000003a2839000000244825263c00000000002a3829000000242548260000000000000000000016002425252600000011000000000000003a2425252600000045111111113a282828242525260016005520c0c0f52828382824252526000000650000003e2a2828282425252600000000000000000000002a2448252600000000000000000000000024252526000000000000000000000000242525260000000011000000000000002425482628282828271300000000003a2425252629112a283039001100003a282425252600750010372828f52828282824252526000000003e000000000000002425252600000000000000000000003d31d82526000011000000000000000000c0242526000075000000000000000000c024252639000000000000000000000021c825262a390000000000001100163a24254826112a390011000011452838382425252675002828f52828f95528102824482526003a29000000003e65382810242525263a290000000000000000002a31d82526290000000000000000000000c0242526000800000000000000000000c024252600000000000000000000000021c82526111111115858585811111111242548c9222222f828282828fc222222c848252525d932332900002aff32d82525252525d933283e00000000002831d82525252526282900000000001c2a28244825254826280001001212002c3f282425252525c922222222222222222222c8252525252525482525252525252548252525", --rgb
}

--list of music switch triggers
--assigned levels will start the tracks set here
music_switches={
	[13]=30,
	[14]=20,
	[24]=30,
	[25]=10,
	[32]=30,
}

--@end

--tiles stack
--assigned objects will spawn from tiles set here
tiles={}
foreach(split([[
1,player_spawn
8,key
11,platform
12,platform
18,spring
19,spring
20,chest
22,balloon
23,fall_floor
26,fruit
45,fly_fruit
64,fake_wall
86,message
96,big_chest
118,flag
192,on_off_switch
208,on_off_block
224,on_off_block
244,laser_block
245,laser_block
246,laser_block
247,laser_block
248,laser_block
249,laser_block
250,laser_block
251,laser_block
252,laser_block
253,laser_block
254,laser_block
255,laser_block
139,character
140,character
141,character
142,character
143,character
155,character
156,character
157,character
158,character
159,character
171,character
172,character
174,character
175,character

]],"\n"),function(t)
 local tile,obj=unpack(split(t))
 tiles[tile]=_ENV[obj]
end)

--[[

short on tokens?
everything below this comment
is just for grabbing data
rather than loading it
and can be safely removed!

--]]

--copy mapdata string to clipboard
function get_mapdata(x,y,w,h)
	local reserve=""
	for i=0,w*h-1 do
		reserve..=num2hex(mget(x+i%w,y+i\w))
	end
	printh(reserve,"@clip")
end

--convert mapdata to memory data
function num2hex(v)
	return sub(tostr(v,true),5,6)
end
-->8
menuitem(1,"practice mod", function()
  -- 1-indexed highest level you can scroll to
  lvl_max=32
  
  -- update per level globals (reset fruits, powerups, etc.)
  function level_globals(level)
    -- reset fruit
    got_fruit={}
    -- dash power-up
    max_djump=((level>24 and not gemskip) or level==30) and 2 or 1
    new_bg=level>24 and true or nil
  end
  
  -- additional globals
  showdebug=true
  last_time=0
  
  -- reset frame counter, show last time during spawn
  function reset_frame_count(last)
    last_time=last
    level_time=nil
  end

  --set background details
  bg_col,cloud_col=134,5
  
  -- draw button for input display
  function draw_button(x,y,b)
    rectfill(x,y,x+2,y+2,btn(b) and 7 or 1)
  end

  -- override player init (start frame counter)
  _player_init=player.init
  function player.init(this)
    _player_init(this)
    level_time=0
  end
  
  -- override kill_player (freeze frame count and restart level)
  _kill_player=kill_player
  function kill_player(obj)
    _kill_player(obj)
    reset_frame_count(level_time)
  end
  
  -- override next_room (freeze frame count and restart level)
  function next_level()
    will_restart=true
    delay_restart=1
    reset_frame_count(level_time)
  end
  
  -- override load_room (update globals, manage music, etc.)
  _load_level=load_level
  function load_level(lvl)
    pause_player=false
    flash_bg=false
    will_restart=false
    delay_restart=0
    dead_particles={}
    level_globals(lvl)
	if lvl > 24 then bg_col,cloud_col=142,9
	else bg_col,cloud_col=134,5 end
    _load_level(lvl)
    music(-1)
  end
  
  -- override _update (frame counter and practice mod controls)
  __update=_update
  function _update()
    if level_time and level_time<999 then
      level_time+=1
    end
    if btnp(2,1) then
      showdebug=not showdebug
    end
    if btnp(5,1) then
      gemskip=not gemskip
      reset_frame_count(0)
      load_level(lvl_id)
    end
    for i=0,1 do
      if btnp(i,1) then
        reset_frame_count(0)
        local lvl=clamp(lvl_id+2*i-1,1,lvl_max)
        load_level(lvl)
      end
    end
    __update()
  end
  
  -- override _draw (draw frame counter and input display)
  __draw=_draw
  function _draw()
    __draw()
    if showdebug then
    		camera()
      -- draw frame counter
      rectfill(2,2,14,8,0)
      local t=level_time and level_time or last_time
      print(sub('00',1,3-#tostr(t)),3,3,1)
      print(t,15-4*#tostr(t),3,7)
      -- draw input display
      rectfill(16,2,37,10,0)
      draw_button(26,7,0) -- l
      draw_button(34,7,1) -- r
      draw_button(30,3,2) -- u
      draw_button(30,7,3) -- d
      draw_button(17,7,4) -- z
      draw_button(21,7,5) -- x
    end
  end
  
  -- override draw_time (hide it)
  function draw_time() end

  -- entry point
  start_game=false
  frames=0
  seconds=0
  minutes=0
  deaths=0
  max_djump=1
  load_level(1)
  menuitem(1) menuitem(2)
end)
clamp=mid
-->8
_map=map
function map(cell_x, cell_y, sx, sy, cell_w, cell_h, layers)
    if not cell_w then 
        return
    end 
    _map(cell_x, cell_y, sx, sy, cell_w, cell_h, layers)
end 
__gfx__
000000000000000000000000099aaaa0000000000000000000000000099aaaa0000000000000000000000000000000000000000033b666677666666776666b33
00000000099aaaa0099aaaa09999aaaa099aaaa00aaaa900000000009999aaaa000550000005500000005000333b6666666666675eeeeee55eeeeee55eeeeee5
000000009999aaaa9999aaaa698ffff89999aaaaaaaa9990099aaaa069feffe8005660000005600000005000098e55eeeeeeeee00004e00000000000000e4000
00000000698ffff8698ffff888feffe8698ffff88ffff8609999aaaa88fffff80056600000056000000050009a8e5ee5555550000004e00000000000000e4000
0000000088feffe888feffe808fffff088feffe88effef80698ffff888fffff8005445500005450000005000099e5e5555000000004e0000000000000000e400
0000000008fffff008fffff00069960008fffff00fffff8088fffff8086996800058b5500005850000005000000000000000000044ee0000000000000000ee44
00000000006996000069960005000050056996000069965008feffe0009999000058bd500005b500000050000000000000000000ee00000000000000000000ee
00000000005005000050005000000000000005000000500005599650005005000000000000000000000000000000000000000000000000000000000000000000
44444444000000000000000000000000000000000000000000333300e555555ee555555ee555055e00000300e5e5e5e507777000000000000000000070000000
440000440000000000000000000900004eeeeee400000000033333305aa44aa55aa4eaa55aae05a50003b030e7e6e7e67dddd700007700000770070007000007
400000040000000000000000000a4e4eaee3b3ee00000000037333305a44aa455a445a45e5e00e45009b9700776677666dddd600007770700777000000000000
400000040607060709aaaa90000a5e5eeeeb3bee0000000003333330544aa4455e5eae45000000ee0999897070607060611dd600077777700770000000000000
400000040607060700ee5400000ae5e5eee3b3ee000000000333333054aa44a554ae45e55e000000098999907060706007117000077777700000700000000000
40000004667766770045ee00000ae4e4aeee38ee00000000033333305aa44aa55aa45aa55ae00e55099999800000000071111700077777700000077000000000
440000446e7e6e7e00ee5400000900004eeeeee400000000003333005a44aa455a4eaa455ae0ea45089989900000000061111676070777000007077007000070
444444445e5e5e5e0045ee0000000000022002200000000000000000e555555ee555555eee00e55e008999000000000056666567000000007000000000000000
44e55e4444e55e4444e55e4444e55e4445663666666666666666365444e55e444444444444444444444444445660000066666676000033300000333000003330
4555555445555555555555555555555445633666666666666663365445555554444444444444400000044444ee6660006eeee667000333330003333300033333
e533635ee5633666666336666663365ee5633666666666666663365ee563365e444444444440000000000444577000006844c676000333330003333300033333
5536665555333333633333336333335555333366666666666633335555333355444444444400000000000044ee77700065445644005633360056333600563336
55666355553333363333333633333355553333666666666666333355553333554444444444000000000000445660000064444640055666660556666605566666
e536335ee5633666666336666663365ee5633666666666666663365555633655444444444000000000000004ee666000666666000500889005009a8005000900
4555555445633666666666666663365445633666666666666663365ee563365e444444444000000000000004577000004466440000008a900000080000000000
44e55e4445636666666666666663665445636666666666666663665445636654444444444000000000000004ee777000eeeeee00000008000000000000000000
4566365445663666666666666666365444e55e4444e55e4444e55e4445663654444444444000000000000004000777ee000000000000000000044000000b3000
4563365445633666666666666663365445555555555555555555555445633654400440044000000000000004000007750ee0000000000ee000044000003b3b00
e563365ee5633666666336666663365ee5633666666666666663365ee563365e400440044000000000000004000666eeeeeee000000eeeee00eeee0000b3bb00
553333555533333363333333633333555533333363333333633333555533335544444444440000000000004400000665444e85500558e444eeeeeeee0033b300
5533335555333336333333363333335555333336333333363333335555333355444444444400000000000044000777ee04445d7557d54440049aaa40000ee000
e563365ee5633666666336666663365ee5633666666666666663365ee563365e400440044440000000000444000007755e045dd55dd540e50009a00000222800
4563365445555555555555555555555445555555555555555555555445555554400440044444400000044444000666eeee000550055000ee0000000000222800
4563665444e55e4444e55e4444e55e4444e55e4444e55e4444e55e4444e55e4444444444444444444444444400000665e00000000000000e0000000000028000
44e55eee0000000057777777777777777777777557777775000000000000000066666666000000000000000000000a0a0a000000000000000000000000000000
455554440000000070000776000077600000776770007767000000000000000063366336000008006600000000000e0e0e000000000000000a00000000000000
e533555500000000700077600007760000077607700776070eefcfccffcffee0633e533600000056ee600000000066666666666666666000050a000000000000
5536633600000000700776000077600000776007707760070e111cffcffaaae066eee56600000065ee6000000000600000000000000060000505000000000000
5556666600000000707760000776000007760007777600070fd177777ff99af0664eee66000006eee600000a000060a99aaaa99aaaa060000e0e000000000000
e453666600000000777600007760000077600007776000070f1d6e577f8889f06334e336000006ee650000050a00600000000000000066666666600000000000
e453663300000000776000077600000776000007760000070c11777e7f282ac0633663360000006655000005050060aaaa9aaaaa99a060000000600000000000
e456663300000000760000776000007760000077700000770fcf75577f828ff06666666600000005555000050500600000000000000060a9a990600000000000
e456663300000000700007760000077600000777700007770fcc777563888fc0000000000000000eeee0000e0e0060aa99aaa9aaaaa060000000655550000000
e453663300000000700077600000776000007767700077670fff657773ffccf000000000000000666666666666666000000000000000609aa9a060e000000000
e453666600000000700776000007760000077607700776070cff77777bfcfff00000000000000060000000000000609aaaaaaaa99aa0600000006e0000000000
5556666600000000707760000077600000776007707760070fccfff333fffcf00000000000000000000000000000000000000000000000000000000000000000
5536633600000000777600000776000007760007777600070efffcffcffcffe04444444422222200022222000333330030000300330033000111110011000100
e533555500000000776000007760000077600007776000070eefcffcffcffee04444444422222220222222203333333033000330330033301111111011000110
45555444000000007600000776000007760000077600000705556556655655504444444400220000220002203300033033000330333333001100011011100110
44e55eee00000000700000776000007760000077700000770044000000004400444444440088000088000880bb000000bbbbbbb00bbbb000dd000dd0dddd0dd0
0000000000000000700007760000077600000777700007770077770040000000000000040088000088888880bb000bb0bbbbbbb000bb0000dd000dd0dd0dddd0
0000000000000000700077600000776000007767700077670700007040000000000000040088000088000880bbbbbbb0bb000bb000bb0000ddddddd0dd00ddd0
0444eeee000000007007760000077600000776077007760760770007440000000000004400880000880008800bbbbb00bb000bb000bb00000ddddd00dd000dd0
49422222000000007077600000776000007760077077600760778807444400000000444400000000000000000000000000000000000000000000000000000000
4422882200000000777600000776000007760007777600076008880744444444444444440000006000000000000060aa99aaaaaaa9a060000000600000000000
42288222000000007760000077600000776000077760000760088807444444444444444400000060a99aaaa99aa0600000000000000060aa9a90600000000000
e22222aa000000007600000776000007760000077600000707000070444444444444444400000060000000000000609aaaaaa99aaa9060000000655555000000
eeeeee990000000057777777777777777777777557777775007777004444444444444444000000609aaaa9aaaa9060000000000000006099aaa060e000000000
0e2222aa00000000577777777777777777777775577777750111108801111088011110880000006000000000000060a9aa99aaaa9aa0600000006e0000000000
0e2882a90000000070007760000077600000776770007767117b11551177115511b7115500000000a090a0a090a0000000000000000000a090a0000000000000
0e28822a00000000700776000007760000077607700776071766b1dd176671dd1b6671dd0000006000000000000060a0a0a0a090a0a060000000600000000000
0e28222200000000707760000077600000776007707760071766719d1766719d1766719d00000000000000000000000000000000000000000000000000000000
042222880000000077760000077600000776000777760007117711dd11bb11dd117711dd00000060000000000000600000000000000060000000600000000000
044228880000000077600000776000007760000777600007111111dd111111dd111111dd00000000000000000000000000000000000000000000000000000000
04942222000000007600000776000007760000077600000755555555555555555555555500000000000000000000000000000000000000000000000000000000
04444eee000000005777777777777777777777755777777504400440044004400440044000000000000000000000000000000000000000000000000000000000
5262820000008200000082920000000000000000000000000000e0e0e0f0425200000000000000000000000000000000aa0000aa00aa99000056660000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000099aa00aaa6aa6a1aa99991051ddd000aaaa990
526211111111111111111111111111111100000000000000000000000000425200000000000000000000000009999aa0556d56d51181811101171710aaaa9999
000000000000000000000000000000000000000000000000000000000000000000000000000000000000000001171710aaa5ff5a01991160011199102fffff96
529c22323737373737373737373747123200000000000000000000000000425200000000000000000000000001119910aaf3ff3a067776101666666111f11f22
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000001bb6bb610afffff006bbb6b0177776710ffffff2
529d233300000000000000000000d342620000001100000011000000000042520000000000000000000000001119bb910077670006bbb6100177767000699600
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000119559000500500099599111199599000500500
846200e30000000000000000000000426200000054b200007293000000a3425200000000000000000000000000ffff00099999900099aa000000000000000000
000000000000000000000000000000000000000000000000000000000000000000000000000000000000000006ff6ff09699699909999aa0099aaaa000111100
5262008682828276001100000000005e330000005500000003828282828242840000000000000000000000005d65d6555d65d655111717109999aaaa04444440
000000000000000000000000000000000000000000000000000000000000000000000000000000000000000005ff5fd095ff59991611991069bffffb01449440
5262828282828282827293000000a35f71000000559300a3038283828382425200000000000000000000000009ff9fd09dffd99901677761bbf4ff4b11172711
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffffff00fffff900b6bbb61bbfffffb11178711
52628292000000a2820382828282825f710000b35582828203828201828242520000000000000000000000000076770000767700016bbb60b069960b01177710
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000050050000500500119959900050050011995990
5262920000001100a20392000000a25f710000b3569200a203828282828242520000000000000000000000000000006000666500000000000000000000aa9900
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000056665000ddd15000000000000000000aaaa990
52620000000002000003000000000000000000006f0000b303829200a28242520000000000000000000000000565555001717110000000000ee444e087887888
000000000000000000000000000000000000000000000000000000000000000000000000000000000000000006fffff001991110000000004efffff488998888
5262c3000000b100000300000000000000000000000000b3738200610082425200000000000000000000000006f5ff501666666100000000e4f5ff5e88888888
000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000fffff0176777710006600000fffff088aaaa88
526200000000000000030000000000000000000000000000e3820000008242520000000000000000000000000044840007677710000760000044840009aaaa90
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000050050009959911000770000050050000999900
52620000000000000003000000000000000000000000000000827685868242520000000000000000000000000062000000002600776666666666666666666677
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000062000000002600666666655666666556666666
846200000010000000030000000000000000000000000000008282828282428400000000000000000000000000620000000026000eee0000000000000000eee0
000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000620000000026000ee000000000000000000ee0
526200001222320000030000000000000000000072310000008201820182425200000000000000000000000000662220022266000ee000000000000000000ee0
000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000e6666006666e000e4000000000000000000e40
526200004284620000033100000000000000000003000000008282828282425200000000000000000000000000e000e00e000e00044000000000000000000440
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000040004004000400044000000000000000000440
2288882211dddd112288882211dddd11456636666666365445663666666636544566366666663654456636544566365445663666666636544566365445663654
288778821dddddd1288228821dddddd1556336666663365555633666666336555563366666633655556336544563365555633666666336555563365445633655
88766788d67dd76d88222288d11dd11d6663366666633666666336666663366666633666666336666663365ee563366666633666666336666663365ee5633666
87688678dd6776dd82288228dd1111dd633333666633333363333333633333336333336666333333633333555533333363333366663333336333335555333333
86788768dd7667dd82288228dd1111dd333333666633333633333336333333363333336666333336333333555533333633333366663333363333335555333336
88677688d76dd67d88222288d11dd11d6663366666633666666336666663366666633666666336666663365ee563366666633666666336666663365ee5633666
288668821dddddd1288228821dddddd1556336666663365555555555555555556666666666666666666666544566666655555555555555555555555445555555
2288882211dddd112288882211dddd11456366666663665444e55e4444e55e446666666666666666666666544566666644e55e4444e55e4444e55e4444e55e44
2282282222800822000000000eee55e0456636544566365444e55e4444e55e446666666666666666666666544566666644e55e4444e55e4444e55e4444e55e44
2888888228800882000000000e0050e0556336544563365555555555555555556666666666666666666666544566666655555555555555555555555445555555
8888888888000088000000000e0050e06663365ee5633666666336666663366666633666666336666663365ee563366666633666666336666663365ee5633666
2882288200000000000000000e05eee0633333555533333363333333633333336333336666333333633333555533333363333366663333336333335555333333
2882288200000000000000000eee50e0333333555533333633333336333333363333336666333336333333555533333633333366663333363333335555333336
8888888888000088000000000e0500e06663365ee5633666666336666663366666633666666336666663365ee563366666633666666336666663365ee5633666
2888888228800882000000000e0500e0666336544563366655633666666336555563366666633655556336544563365555633666666336555563365445633655
2282282222800822000000000e55eee0666366544563666645636666666366544563666666636654456366544563665445636666666366544563665445636654
11d00d1111d11d1100ee5e000eee55e06666365445663666456636540000000000000000000000000000000000000000454ee45444eeee4444eeee4444eeee44
1dd00dd11dddddd100e05e000e0050e066633654456336665563365500000000000000000000000000000000000000004e5225e44e4224e54e4224e45e4224e4
dd0000dddddddddd00e05e000e0050e06663365ee5633666666336660000000000000000000000000000000000000000e427224ee4272254e427224e4527224e
000000001dd11dd100e5ee000e05eee06333335555333333633333330000000000000000000000000000000000000000e272222ee272222ee272222ee272222e
000000001dd11dd100ee5e000eee00e03333335555333336333333360000000000000000000000000000000000000000e222222ee222222ee222222ee222222e
dd0000dddddddddd00e50e000e5500e06663365ee5633666666336660000000000000000000000000000000000000000e422224ee4222254e422224e4522224e
1dd00dd11dddddd100e50e004444444455633654456336556666666600000000000000000000000000000000000000004e4224e44e4224e54e5225e45e4224e4
11d00d1111d11d1100e5ee0044444444456366544563665466666666000000000000000000000000000000000000000044eeee4444eeee44454ee45444eeee44
454ee45444eeee4444eeee4444eeee44453bb35444eeee4444eeee4444eeee444528825444eeee4444eeee4444eeee44451dd15444eeee4444eeee4444eeee44
4e5115e44e4114e54e4114e45e4114e44e5335e44e4334e54e4334e45e4334e44e5225e44e4224e54e4224e45e4224e44e5115e44e4114e54e4114e45e4114e4
e417114ee4171154e417114e4517114ee437b34ee437b353e437b34e3537b34ee427824ee4278252e427824e2527824ee417d14ee417d151e417d14e1517d14e
e171111ee171111ee171111ee171111ee37bbb3ee37bbb3be37bbb3eb37bbb3ee278882ee2788828e278882e8278882ee17ddd1ee17ddd1de17ddd1ed17ddd1e
e111111ee111111ee111111ee111111ee3bbbb3ee3bbbb3be3bbbb3eb3bbbb3ee288882ee2888828e288882e8288882ee1dddd1ee1dddd1de1dddd1ed1dddd1e
e411114ee4111154e411114e4511114ee43bb34ee43bb353e43bb34e353bb34ee428824ee4288252e428824e2528824ee41dd14ee41dd151e41dd14e151dd14e
4e4114e44e4114e54e5115e45e4114e44e4334e44e4334e54e5335e45e4334e44e4224e44e4224e54e5225e45e4224e44e4114e44e4114e54e5115e45e4114e4
44eeee4444eeee44454ee45444eeee4444eeee4444eeee44453bb35444eeee4444eeee4444eeee444528825444eeee4444eeee4444eeee44451dd15444eeee44
__label__
cccccccccccccccccccccccccccccccccccccc775500000000000000000000000000000000000000000000000000000000000000000000000000000000000000
cccccccccccccccccccccccccccccccccccccc776670000000000000000000000000070000000000000000000000000000000000000000000000000000000000
ccccccccccccccccccccccccccccccccc77ccc776777711111111111111110000000000000000000000000000000000000000000000000000000000000000000
ccccccccccccccccccccccccccccccccc77ccc776661111111111111111110000000000000000000000000000000000000000000000000000000000000000000
ccccccccccccccccccccccccccccccccccccc7775511111111111111111110000000000000000000000000000000000000000000000000000000000000000000
cccccccccccccccccccccccccccccccccccc77776671111111111111111110000000000000000000000000000000000000000000000000000000000000000000
cccccccccccccccccccc77cccccccccc777777776777711111111111111110000000000000000000000000000000000000000000000000000000000000000000
cccccccccccccccccccc77cccccccccc777777756661111111111111111110000000000000000000000000000000000000000000000000000000000000000000
cccccccccccccccccccccccccccccc77555555551111111111111111111110000000000000000000000000000000000000000000000000000000000000000000
ccccccccccccccccccccccccccccc777555555500000000000000000000000000000000000000000000000000000000000000000000000000000007000000000
ccccccccccccccccccccccccccccc777555555000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
cccccccccccccccccccccccccccc7777555550000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
cccccccccccccccccccccccccccc7777555500000000000000000000000000000000000000000000000000000000000600000000000000000000000000000000
ccccccccccccccccccccccccccccc777555000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
ccccccccccccccccccccccccccccc777550000000300b0b000000000000000000000000000000000000000000000000000000000000000000000000000000000
ccccccccccccccccccc6cccccccccc7750000000003b330000000000000000000000000000000000000000000007000000000000000000000000000000000000
cccccccccccccccccccccccccccccc77000000000288882000000000000000000000000000000000000000000000000000000000000000000000000000000000
cccccccccccccccccccccccccccccc77000000700898888000000000000000000000000000000111111111111111111111111111111111111111111111110000
ccccccccccccccccccccccccc77ccc77000000000888898000000000000000000000000000000111111111111111111111111111111111111111111111110000
ccccccccccccccccccccccccc77ccc77070000000889888000000000000000000000000000000111111111111111111111111111111111111111111111110000
ccccccccccccccccccc77cccccccc777000000000288882000000000000000000000000000000111111111111111111111111111111111111111111111110000
ccccccccccccccccc777777ccccc7777000000000028820000000000000000000000000000000111111111111111111111111111117111111111111111110000
cccccccccccccccc7777777777777777000000000000000000000000000000000000000000000111111111111111111111111111111111111111111111110000
cccccccccccccccc7777777777777775000000000000000000000000000000000000000000000111111111111111111111111111111111111111111111110000
cccccccccccccc775777777566656665000006000000000000000000000000000000000000000111111111111111111111111111111111111111111111110000
ccccccc66cccc7777777777767656765000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
ccccccc66cccc777777c777767706770000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
cccccccccccc777777cccc7707000700000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
cccccccccccc777777cccc7707000700000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
ccccccccccccc777777cc77700000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
ccccccccccccc7777777777700000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
cccccccccccccc775777777500000000000000000000000000000000000000000000000000111111111111111111111111111111111111111111111111111111
cccccccccccccc776665666700000000000000000000000000000000000000000000000000111111111111111111111111111111111771111111111111111111
ccccccccccccc7776766676500000000000000000000000000000000000000000000000000111111111111111111111111111111111771111111111111111111
ccccccccccccc7776770677000000000000000000000000000000000000000000000000000111111111111111111111111111111111111111111111111111111
cccccccccccc77770700070000000000000000000000000000000000000000000000000000111111111111111111111111111111111111111111111111111111
cccccccccccc77770700070000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
ccccccccccccc7770000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
ccccccccccccc7770000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
cccccccccccccc770000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
cccccccccccccc770000000000000000000000000000000000000000001111111111111111111111111111111111110000000000000000000000000000000000
ccccccccccccc7770000000000000000000000000000000000000000001111111111111111111111111111111111110000000000000000000000000000000000
ccccccccccccc7770000000000000000000000000000000000000000001111111111111111111111111111111111110000000000000000000000000000000000
cccccccccccc77770000000000000000000000000000000000000000001111111111111111111111111111111111110000000000000000000000000000000000
cccccccccccc77770000000000000000000000000000000000000000001111111111111111111111111111111111110000000000000000000000000000000000
ccccccccccccc7770000000000000000000000000000000000000000001111111111111111111111111111111111110000000000000000000000000000000000
ccccccccccccc7770000000000000000000000000000111111111111111111111111111111111111111111111111110000000000000000000000000000000000
cccccccccccccc770000000000000000000000000000111111111111111111111111111111111111611111111111110000000000000000000000000000000000
cccccccccccccc770000000000000000000000000000111111111111111111111111111111111111111111111111110000000000000000000000000000000000
cccccccccccccc770000000000000000000000000000111111111111111111111111111111111111111111111111110000000000000000000000000000000000
ccccccccc77ccc770000000000000000000000000000111111111111111111111111111111111111111111111110000000000000000000000000000000000000
ccccccccc77ccc770000000000000000000000000000111111111111111111111111111111111111111111111110000000000000000000000000000000000000
ccccccccccccc7770000000000000000000000000000111111111111111111111111111111111111111111111110000000000000000000000000000000000000
cccccccccccc77770000000000000000000000000000111111111111111111111111111111111111111111111110000000000000000000000000000000000000
cccccccc777777770000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
cccccccc777777750000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
cccccc77551111111111111111111111111111111111111111111111111111111100000000000000000000000000000000000000000000000000000000000000
cccccc77667111111111111111111111111111111111111111111111111111111100000000000000000000000000000000000000000000000000000000000000
c77ccc77677771111111111111111111111111111111111111111111111111111100000000000000000000000000000000000000000000000600000000000000
c77ccc77666111111111111111111111111111111111111111111111111111111100000000000000000000000000000000000000000000000000000000000000
ccccc777551111111111111111111111111111111111111111111111111111111100000000000000000000000000000000000000000000000000000000000000
cccc7777667111111111111111111111111111111111111111111111111111111100000000000000000000000000000000000000000000000000000000000000
77777777677771000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
77777775666111000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
55555555511111111000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
51555555551111111000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
55551155555111111000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
55551155555511111000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
55555555555551111000000000000000070000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
55155555555555111000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
55555555555555500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
55555555555555550000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
55555555500000000000000000000000000000000000000000000000000000000001111111111111111111114999999449999994499999941110000000000000
55555555550000000000000000000000000000000000000000000000000000000001111111111111111411119111111991111119911111191111100000000000
55555555555000000000000000000000000000006000000000000000000000000001111111111111111951519111111991111119911111191111100000000000
55555555555500000000000000000000000000000000000000000000000000000001111111111111111915159111111991111119911111191111100000000000
55555555555550000000000000000000000000000000000000000000000000000001111111111111111915159111111991111119911111191111100000000000
55555555555555000000000000000000000000000000000000000000000000000001111111111111111951519111111991111119911111191111100000000000
55555555555555500000000000000000000000000000000000000000000000000001111111111111111411119111111991111119911111191111100000000000
55555555555555550000000000000000000000000000000000000000000000000001111111111111111111114999999449999994499999941111100000000000
55555555555555555555555500000000077777700000000000000000000000000000000000000111111111111111111111111111111111111111100000000000
55555555555555555555555000000000777777770011111111111111111111111111111111111111111111111111111111111111111111111111100000000000
55555555555555555555550000000000777777770011111111111111111111111111111111111111111111111111111111000000000000000000000000000000
55555555555555555555500000000000777733770011111111111111111111111111111111111111111111111111111111000000000000000000000000000000
55555555555555555555000000000000777733770011111111111111111117711111111111111111111111111111111111000000000000000000000000000000
55555555555555555550000000000000737733370011111111111111111117711111111111111111111111111111111111000000000000000000000000000000
555555555555555555000000000000007333bb370011111111111111111111111111111111111111111111111111111111000000000000000000000000000000
555555555555555550000000000000000333bb300011111111111111111111111111111111111111111111111111111111000000000000000000000000000000
55555555555555555000000000060000033333300000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
5555555555555555550000000000000003b33330000000008888888000ee0ee00000000000000000000000000000000000000000000000000000000000000000
5555555555555555555000000000003003333330000000088888888800eeeee00000000000000000000000000000000000000000000000000000000000000000
555555555555555555550000000000b00333b33000000008888ffff8000e8e000000000000000000000000000000000000000000000000000000000000000000
55555555555555555555500000000b30003333000000b00888f1ff1800eeeee00000000000000000000000000000000000000000000000000000000000000000
55555555555555555555550003000b0000044000000b000088fffff000ee3ee00000000000000000000000000000000000000000000000000000000000000000
55555555555555555555555000b0b30000044000030b0030083333000000b0000000000111111111111111111111111111888811111111110000000000000000
555555555555555555555555003033000099990003033030007007000000b0000000000111111111111111111111111118888881111111110000000000000000
55555555555555555555555557777777777777777777777557777777777777750000000111111111111111111111111118788881111111110000000000000005
55555551155555555555555577777777777777777777777777777777777777770000000111111111111111111111111118888881111111110000000000000055
5555550000555555550000557777ccccc777777ccccc77777777cccccccc77770000000111111111111111111111111118888881111111110000000000000555
555550000005555555000055777cccccccc77cccccccc777777cccccccccc7770000000111111111111111111111111118888881111111110000000000005555
55550000000055555500005577cccccccccccccccccccc7777cccccccccccc770000000111111111111111111111111111888811111111110000000000055555
55500000000005555500005577cc77ccccccccccccc7cc7777cc77ccccc7cc770000000111111111111111111111111111161111111111110000000000555555
55000000000000555555555577cc77cccccccccccccccc7777cc77cccccccc770000000111111111111111111111111111161111111111110000000005555555
50000000000000055555555577cccccccccccccccccccc7777cccccccccccc770000000111111111111111111111111111161111111111110000000055555555
00000000000000005555555577cccccccccccccccccccc7777cccccccccccc775000000000000005500000000000000000006000000000050000000055555555
000000000000000005555555777cccccccccccccccccc77777cccccccccccc775500000000000055550000000000000000006000000000550000000050555555
000000000000000000555555777cccccccccccccccccc77777cc7cccc77ccc775550000000000555555000000000000000006000000005550000000055550055
0000000000000000000555557777cccccccccccccccc777777ccccccc77ccc775555000000005555555500000000000000006000000055550600000055550055
0000000000000000000055557777cccccccccccccccc7777777cccccccccc7775555511111155555555555551111111100000000000555550000000055555555
000000000000000000000555777cccccccccccccccccc7777777cccccccc77775555551111555555555555551111111100000000005555550000000055055555
000000000000000000000055777cccccccccccccccccc77777777777777777775555555115555555555555551111111100000000055555550000000055555555
00000000000000006600000577cccccccccccccccccccc7757777777777777755555555555555555555555551111111100000000555555550000000055555555
00000000000000006600000077cccccccccccccccccccccc77777775555555555555555555555555111111111111111100000000555555555000000055555555
000000000000000000000000777ccccccccccccccccccccc77777777155555555555555555555551111111111111111100000000555555555500000055555555
000000000000000000000000777ccccccccccccccccccccccccc7777005555555555555555555511111111111111111111111111555555555551110055555555
0000000000000000007000707777ccccccccccccccccccccccccc777000555555555555555555111111111111111111111111111555555555555110055555555
0000000000000000007000707777cccccccccccccccccccccccccc77000155555555555555551111111111111111111111111111555555555555510055555555
000000000000000006770677777cccccccccccccccccccccccc7cc77000115555555555555511111111111111111111111111111555555555555550055555555
000000000000000056765676777ccccccccccccccccccccccccccc77000111555555555555111111111111111111111111111111555555555555555055555555
00000000000000005666566677cccccccccccccccccccccccccccc77000111155555555551111111111111111111111111111111555555555555555555555555
000000000000000557777777cccccccccccccccccccccccccccccc77000111155555555511111111111111111111111111111115555555555555555555555555
000000000000005577777777ccccccccccccccccccccccccccccc777000000555555555000000000000000001111111111111155555555551555555555555555
00000000000005557777ccccccccccccccccccccccccccccccccc777000005555555550000000000000000001111111111111555555555551155555555555555
0000000000005555777cccccccccccc6cccccccccccccccccccc7777000055555555500000000000000000001111111111115555555555551115555555555555
000000000005555577cccccccccccccccccccccccccccccccccc7777000555555555000000000000000000000000000000055555575555550000555555555555
000000000055555577cc77ccccccccccccccccccccccccccccccc677005555555550000000000000000000000000000000555555555555550000055555555555
000000000555555577cc77ccccccccccccccccccccccccccccccc777055555555500000000000000000000000000000005555555555555550000005555555555
000000005555555577cccccccccccccccccccccccccccccccccccc77555555555000000000000000000000000000000055555555555555550000000555555555

__gff__
0000000000000000000000000008080804020000000000000000000202000000030303030303030304040402020000000303030303030303040404020202020200001313131302020300000002020202000013131313020204000000020202020000131313130004040202020202020200001313131300000002020202020202
0000000000000000000000020202020200000000000000000000000202020202000000000000000000000002020202020000000000000000000000020208080800000000030303030303030303030303000000020303030303030303030303030000020203030300000000000000000000000000000000000000000000000000
__map__
482525252525252548252525252628282828242548252525252525252525482500000000000000e200e200e2000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
252525482525252525252548d93328292a2831d825252525254825252525252500000000000000e200e200e2000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
252525252525482525252525262828000028282425252548252525254825252500000000000000e200e200e2000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
2548252525d9323232323232fd282900002a2831323232323232d8252525252500000000000000d300d300d3000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
252525d93233003e0000003e00000000000000003e0000003e003132d825482500000000000000d300d300d3000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
2525d93300000000000011000000000000000000001100000000000031d8252500000000000000d300d300d30000000000000000000000000000000000000000003a2828282839000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
482526000000000000002000000000000000000000200000000000000031d82500000000000000d300d300d33a000000ac00390000000000000000000000003a282828292a2828283900000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
2525263f0000000000000000000000000000000000000000000000000000242500000000000000d300d300d3280e0e0e0e0e2800000000000000000000003a2828293e00003e2a282839000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
2548c923111100000000000016000011110000000000000000000000003d242500000000000000d300d300d328000000003a28000000000000000000000028293e0000000000003e2a28000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
25d932c735fa0000000011003a2828343628283900110000000000000000244800000000000000e300e300e328ae00003a28290000000000000000000000280000000000000000000028000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
252629002a280000003b2728382828c0c028102828270000000000000000242500000000000021222222222222222223282900001c000000000000000000280000ad00000000ad000028000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
4826001a00280000003b302828282834362828382830000000000000000024250000000000002425482525252548252629003f3f2c3fab00009f0076000028bbbdbf009e00bbbdbfbc28000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
252639003a280000003b3710282900003e002a282837000000000000000024250000000f2122c82525252525252525c92222222222222222222222222222222222222222222222222222230000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
25c922222223000000001b000000000000000000001b00000000000000002425000000af2425252525252525252525252525252525252525252525252525252525252525252525252525260d0e0e0e00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
254825254826000000000000000000000000000000000000000000000000242500000e0f2425252548252525254825252525254825252525482525252548252525254825252525482525260000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
25d93232323300000000000000000000000000000000000000120000003f2425000000002425252525252525252525252525252525252525252525252525252525252525252525252525260000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
25261b1b1b1be0e00000000000000000000000000000000000200e0e0e0f2448000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
48263c0000000000e00000000000000000000000000000000000000000002425000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
2526000000000000e00000000000000000000000000000000000000000002425000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
2526001600000000110000000000000000000000000000000000000000002425000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
252600000000003b202839000000000000000000001100000000000000002425000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
4826000000000000e02a2828390000000000003a28202b000000000000002425000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
2526111111000000e000002a28283900003a282829e000000000e0e000002448000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
25c9222223000000e0000000002a28282828290000e000000000111111112425000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
252525d933000000e0000000000000000000000000e00000000021222222c825000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
25482526c0282828282839000000000000000000000000000000242548252525000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
25252526c028282828282839000000000000000000000000000031d825254825000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
252525c923282829002a2828000000000000000000000000000000313232d825000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
252548d933282800000028280000000000000000000000000000000000002425000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
25d9323328282839003a282800000000000000000000000000000000003d2425000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
482628282828282828282828d0d0d0d000000000000000000000000000002448000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
25262829002a2829002a282800000000d0d0d0d0000000000000003f00002425000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
__sfx__
0002000036370234702f3701d4702a37017470273701347023370114701e3700e4701a3600c46016350084401233005420196001960019600196003f6003f6003f6003f6003f6003f6003f6003f6003f6003f600
0002000011070130701a0702407000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000300000d07010070160702207000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000200000642008420094200b420224402a4503c6503b6503b6503965036650326502d6502865024640216401d6401a64016630116300e6300b62007620056100361010600106000060000600006000060000600
000400000f0701e070120702207017070260701b0602c060210503105027040360402b0303a030300203e02035010000000000000000000000000000000000000000000000000000000000000000000000000000
000300000977009770097600975008740077300672005715357003470034700347003470034700347003570035700357003570035700347003470034700337003370033700337000070000700007000070000700
00030000241700e1702d1701617034170201603b160281503f1402f120281101d1101011003110001000010000100001000010000100001000010000100001000010000100001000010000100001000010000100
00020000101101211014110161101a120201202613032140321403410000100001000010000100001000010000100001000010000100001000010000100001000010000100001000010000100001000010000100
00030000070700a0700e0701007016070220702f0702f0602c0602c0502f0502f0402c0402c0302f0202f0102c000000000000000000000000000000000000000000000000000000000000000000000000000000
0003000005110071303f6403f6403f6303f6203f6103f6153f6003f6003f600006000060000600006000060000600006000060000600006000060000600006000060000600006000060000600006000060000600
011000200177500605017750170523655017750160500605017750060501705076052365500605017750060501775017050177500605236550177501605006050177500605256050160523655256050177523655
002000001d0401d0401d0301d020180401804018030180201b0301b02022040220461f0351f03016040160401d0401d0401d002130611803018030180021f061240502202016040130201d0401b0221804018040
00100000070700706007050110000707007060030510f0700a0700a0600a0500a0000a0700a0600505005040030700306003000030500c0700c0601105016070160600f071050500a07005050030510a0700a060
000400000c5501c5601057023570195702c5702157037570285703b5702c5703e560315503e540315303e530315203f520315203f520315103f510315103f510315103f510315103f50000500005000050000500
000400002f7402b760267701d7701577015770197701c750177300170015700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700
00030000096450e655066550a6550d6550565511655076550c655046550965511645086350d615006050060500605006050060500605006050060500605006050060500605006050060500605006050060500605
011000001f37518375273752730027300243001d300263002a3001c30019300003000030000300003000030000300003000030000300003000030000300003000030000300003000030000300003000030000300
011000002953429554295741d540225702256018570185701856018500185701856000500165701657216562275142753427554275741f5701f5601f500135201b55135530305602454029570295602257022560
011000200a0700a0500f0710f0500a0600a040110701105007000070001107011050070600704000000000000a0700a0500f0700f0500a0600a0401307113050000000000013070130500f0700f0500000000000
002000002204022030220201b0112404024030270501f0202b0402202027050220202904029030290201601022040220302b0401b030240422403227040180301d0401d0301f0521f0421f0301d0211d0401d030
0108002001770017753f6253b6003c6003b6003f6253160023650236553c600000003f62500000017750170001770017753f6003f6003f625000003f62500000236502365500000000003f625000000000000000
002000200a1400a1300a1201113011120111101b1401b13018152181421813213140131401313013120131100f1400f1300f12011130111201111016142161321315013140131301312013110131101311013100
001000202e750377502e730377302e720377202e71037710227502b750227302b7301d750247501d730247301f750277501f730277301f7202772029750307502973030730297203072029710307102971030710
000600001877035770357703576035750357403573035720357103570000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700
001800202945035710294403571029430377102942037710224503571022440274503c710274403c710274202e450357102e440357102e430377102e420377102e410244402b45035710294503c710294403c710
0018002005570055700557005570055700000005570075700a5700a5700a570000000a570000000a5700357005570055700557000000055700557005570000000a570075700c5700c5700f570000000a57007570
010c00103b6352e6003b625000003b61500000000003360033640336303362033610336103f6003f6150000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000c002024450307102b4503071024440307002b44037700244203a7102b4203a71024410357102b410357101d45033710244503c7101d4403771024440337001d42035700244202e7101d4102e7102441037700
011800200c5700c5600c550000001157011560115500c5000c5700c5600f5710f56013570135600a5700a5600c5700c5600c550000000f5700f5600f550000000a5700a5600a5500f50011570115600a5700a560
001800200c5700c5600c55000000115701156011550000000c5700c5600f5710f56013570135600f5700f5600c5700c5700c5600c5600c5500c5300c5000c5000c5000a5000a5000a50011500115000a5000a500
000c0020247712477024762247523a0103a010187523a0103501035010187523501018750370003700037000227712277222762227001f7711f7721f762247002277122772227620070027771277722776200700
000c0020247712477024762247523a0103a010187503a01035010350101875035010187501870018700007001f7711f7701f7621f7521870000700187511b7002277122770227622275237012370123701237002
000c0000247712477024772247722476224752247422473224722247120070000700007000070000700007002e0002e0002e0102e010350103501033011330102b0102b0102b0102b00030010300123001230012
000c00200c3320c3320c3220c3220c3120c3120c3120c3020c3320c3320c3220c3220c3120c3120c3120c30207332073320732207322073120731207312073020a3320a3320a3220a3220a3120a3120a3120a302
000c00000c3300c3300c3200c3200c3100c3100c3103a0000c3300c3300c3200c3200c3100c3100c3103f0000a3300a3201333013320073300732007310113000a3300a3200a3103c0000f3300f3200f3103a000
00040000336251a605000050000500005000050000500005000050000500005000050000500005000050000500005000050000500005000050000500005000050000500005000050000500005000050000500005
000c00000c3300c3300c3300c3200c3200c3200c3100c3100c3100c31000000000000000000000000000000000000000000000000000000000000000000000000a3000a3000a3000a3000a3310a3300332103320
001000000c3500c3400c3300c3200f3500f3400f3300f320183501834013350133401835013350163401d36022370223702236022350223402232013300133001830018300133001330016300163001d3001d300
000c0000242752b27530275242652b26530265242552b25530255242452b24530245242352b23530235242252b22530225242152b21530215242052b20530205242052b205302053a2052e205002050020500205
001000102f65501075010753f615010753f6152f65501075010753f615010753f6152f6553f615010753f61500005000050000500005000050000500005000050000500005000050000500005000050000500005
0010000016270162701f2711f2701f2701f270182711827013271132701d2711d270162711627016270162701b2711b2701b2701b270000001b200000001b2000000000000000000000000000000000000000000
00080020245753057524545305451b565275651f5752b5751f5452b5451f5352b5351f5252b5251f5152b5151b575275751b545275451b535275351d575295751d545295451d535295351f5752b5751f5452b545
002000200c2650c2650c2550c2550c2450c2450c2350a2310f2650f2650f2550f2550f2450f2450f2351623113265132651325513255132451324513235132351322507240162701326113250132420f2600f250
00100000072750726507255072450f2650f2550c2750c2650c2550c2450c2350c22507275072650725507245072750726507255072450c2650c25511275112651125511245132651325516275162651625516245
000800201f5702b5701f5402b54018550245501b570275701b540275401857024570185402454018530245301b570275701b540275401d530295301d520295201f5702b5701f5402b5401f5302b5301b55027550
00100020112751126511255112451326513255182751826518255182451d2651d2550f2651824513275162550f2750f2650f2550f2451126511255162751626516255162451b2651b255222751f2451826513235
00100010010752f655010753f6152f6553f615010753f615010753f6152f655010752f6553f615010753f61500005000050000500005000050000500005000050000500005000050000500005000050000500005
001000100107501075010753f6152f6553f6153f61501075010753f615010753f6152f6553f6152f6553f61500005000050000500005000050000500005000050000500005000050000500005000050000500005
002000002904029040290302b031290242b021290142b01133044300412e0442e03030044300302b0412b0302e0442e0402e030300312e024300212e024300212b0442e0412b0342e0212b0442b0402903129022
000800202451524515245252452524535245352454524545245552455524565245652457500505245750050524565005052456500505245550050524555005052454500505245350050524525005052451500505
000800201f5151f5151f5251f5251f5351f5351f5451f5451f5551f5551f5651f5651f575000051f575000051f565000051f565000051f555000051f555000051f545000051f535000051f525000051f51500005
000500000373005731077410c741137511b7612437030371275702e5712437030371275702e5712436030361275602e5612435030351275502e5512434030341275402e5412433030331275202e5212431030311
002000200c2750c2650c2550c2450c2350a2650a2550a2450f2750f2650f2550f2450f2350c2650c2550c2450c2750c2650c2550c2450c2350a2650a2550a2450f2750f2650f2550f2450f235112651125511245
002000001327513265132551324513235112651125511245162751626516255162451623513265132551324513275132651325513245132350f2650f2550f2450c25011231162650f24516272162520c2700c255
000300001f3302b33022530295301f3202b32022520295201f3102b31022510295101f3002b300225002950000000000000000000000000000000000000000000000000000000000000000000000000000000000
000b00002935500300293453037030360303551330524300243050030013305243002430500300003002430024305003000030000300003000030000300003000030000300003000030000300003000030000300
001000003c5753c5453c5353c5253c5153c51537555375453a5753a5553a5453a5353a5253a5253a5153a51535575355553554535545355353553535525355253551535515335753355533545335353352533515
00100000355753555535545355353552535525355153551537555375353357533555335453353533525335253a5753a5453a5353a5253a5153a51533575335553354533545335353353533525335253351533515
001000200c0600c0300c0500c0300c0500c0300c0100c0000c0600c0300c0500c0300c0500c0300c0100f0001106011030110501103011010110000a0600a0300a0500a0300a0500a0300a0500a0300a01000000
001000000506005030050500503005010050000706007030070500703007010000000f0600f0300f010000000c0600c0300c0500c0300c0500c0300c0500c0300c0500c0300c010000000c0600c0300c0100c000
0010000003625246150060503615246251b61522625036150060503615116253361522625006051d6250a61537625186152e6251d615006053761537625186152e6251d61511625036150060503615246251d615
00100020326103261032610326103161031610306102e6102a610256101b610136100f6100d6100c6100c6100c6100c6100c6100f610146101d610246102a6102e61030610316103361033610346103461034610
00400000302453020530235332252b23530205302253020530205302253020530205302153020530205302152b2452b2052b23527225292352b2052b2252b2052b2052b2252b2052b2052b2152b2052b2052b215
__music__
01 150a5644
00 0a160c44
00 0a160c44
00 0a0b0c44
00 14131244
00 0a160c44
00 0a160c44
02 0a111244
00 41424344
00 41424344
01 18191a44
00 18191a44
00 1c1b1a44
00 1d1b1a44
00 1f211a44
00 1f1a2144
00 1e1a2244
02 201a2444
00 41424344
00 41424344
01 2a272944
00 2a272944
00 2f2b2944
00 2f2b2c44
00 2f2b2944
00 2f2b2c44
00 2e2d3044
00 34312744
02 35322744
00 41424344
01 3d7e4344
00 3d7e4344
00 3d4a4344
02 3d3e4344
00 41424344
00 41424344
00 41424344
00 41424344
00 41424344
00 41424344
01 383a3c44
02 393b3c44

