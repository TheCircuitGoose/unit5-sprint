# Game Pitch
Hallway Hustle is a top-down 2D stealth game set in a school. You play as a student trying to retrieve confiscated cell phones in hidden cache locations before the bell rings. You must sneak past Mr. Harpoon, a teacher at the school who patrols the hallway and investigates potential cell phone policy violations. Collect as many phones as possible before the bell rings without getting spotted by Mr. Harpoon, otherwise your phones get taken and you lose.

# Autonomous Agent State Diagram
## Agent Name: 
Mr. Harpoon

## States:
``` enum State { PATROL, INVESTIGATE, PURSUE, CONFUSED } ```

* PATROL: Mr. Harpoon wanders randomly around the school.
* INVESTIGATE: Mr. Harpoon moves towards an uncollected phone if he detects it
* PURSUE: Mr. Harpoon moves towards the player if he thinks the player has a phone
* CONFUSED: Mr. Harpoon is stunned temporarily if he cannot determine the origin of a phone noise

## Transitions:
* PATROL -> INVESTIGATE - A phone buzzes within Mr. Harpoon's hearing radius
* INVESTIGATE -> PATROL - Mr. Harpoon collects an uncollected phone
* INVESTIGATE -> CONFUSED - Mr. Harpoon reaches the origin of the sound but cannot find the phone
* CONFUSED -> PATROL - Mr. Harpoon is stunned for a few moments before he continues to patrol
* PATROL -> PURSUE - (Mr. Harpoon is in very close proximity to the player AND the player has at least one phone) OR (The player is in Mr. Harpoon's hearing radius to the player AND a phone the player is carrying a phone)
* PURSUE -> PATROL - The player leaves Mr. Harpoon's targeting radius
* PURSUE -> INVESTIGATE - Mr. Harpoon is distracted by another phone making a noise

# Juice Spec
## Visual Tween
When Mr. Harpoon or the Player collects a phone, the phone will grow in size visually before disappearing and, for the player only, being added to the collected count.

## Particles
When a phone makes a noise, a wave particle will emit from the phone's location.

## Camera
When Mr. Harpoon enters his PURSUE state, the camera will shake briefly. The camera will shake again when Mr. Harpoon catches the player while simultaneously zooming into the place where the capture took place.

## Audio
When a phone makes a noise, one of several notification sounds will play. When Mr. Harpoon enters his PURSUE state, a danger sound will play. When Mr. Harpoon captures the player, a loss sound will play. When a phone is collected by either the player or Mr. Harpoon, a stashing sound will play.

# Signal Map
* A signal will be emitted when a phone is collected to updated the HUD and to trigger the needed visual and audio effects.
* A signal will be emitted when Mr. Harpoon enters PURSUE mode to trigger the needed visual and audio effects.
* A signal will be emitted when Mr. Harpoon captures the player to trigger the game end sequence and display the final score and restart page
This is all I can think of right now, but I may realize I need more later.


# Playtest & Iteration Log
* Zeke used the sprinting mechanic immediately upon entering the game and would repeatedly be captured by Mr. Harpoon. **Improvement**: Add two sets of wave particles to indicate that sprinting makes noise that Mr. Harpoon can detect, even through walls. The first is a constant set of circlular waves eminating from the player while sprinting. The second is a directional wave towards Mr. Harpoon that fires whenever Mr. Harpoon detects the sprinting.
* Juan Jose struggled to escape from Mr. Harpoon at the beginning of the game because walking speed is too slow to get out of the line of sight of Mr. Harpoon's first waypoint but sprinting attracts him faster. **Improvement**: Move Mr. Harpoon further back into the level so it takes him a bit more time to reach the first waypoint, giving the player more time to escape the starting zone.
* Juan Jose took a second to figure out which button to press to collect the phone. **Improvement**: Add a note to the HUD that says "Press e to collect" and "Press shift or control to sprint" that disappear after that action is done for the first time.
* Mr. Soistmann could not find the player. **Improvement**: Make the player green to contrast the grey-blue background.