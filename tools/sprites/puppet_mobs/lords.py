"""The bosses that float or sway more than they walk."""
from puppet_mobs.mob import DrawnMob, wave, with_pointed_end


class Lord(DrawnMob):
    SHEET = "entities/bosses/sprites/{0}.png"
    FRAMES = "entities/bosses/animations/{0}.tres"
    SIZE, GROUND = 160, (80, 112)
    SPEED = DrawnMob.SPEED | {"walk": 8.0}
    CRUMB = 0  # sparks and leaves fly around them
    HOVER = 2  # how many pixels it goes up and down
    SWAY = 0.0  # how many degrees it leans to each side
    LOOKS_AHEAD = False  # the first drawing of the attack serves for the front too

    def walk(self, side, turn):
        drawing = self.poses[side][self.WALK[int(turn * len(self.WALK))]]
        return drawing.draw(self, lean=self.SWAY * wave(turn), by=(0, round(self.HOVER * wave(turn))))

    def facing_attack(self, side, i):
        if side == "down" and self.LOOKS_AHEAD and i < 4:
            return self.attack_poses[0].draw(self, by=(0, -min(i, 2)))
        return super().facing_attack(side, i)


class StormLord(Lord):
    STILL = "storm_lord"
    MIDDLE = {"down": 37.0, "right": 30.0, "up": 37.0}
    ATTACK_MIDDLE = (30.0, 26.0, 26.0, 33.0)
    ATTACK = (0, 0, 0, 0, 1, 2, 2, 3)

    @staticmethod
    def repaired(front, side, back, attack):
        return front, side, back, [attack[0], with_pointed_end(attack[1], 14), with_pointed_end(attack[2], 36), attack[3]]


class TwinTitan(Lord):
    """The cape, the hands and the whirl change between fire and ice from one
    drawing to the next: one of each side, with the whirl of ice, is used."""
    STILL = "twin_titan"
    MIDDLE = {"down": 29.0, "right": 37.0, "up": 29.0}
    ATTACK_MIDDLE = (39.0, 31.0, 0.0, 31.0)
    ATTACK = (0, 0, 0, 0, 1, 1, 1, 3)
    LOOKS_AHEAD = True

    @staticmethod
    def repaired(front, side, back, attack):
        return [front[1]] * 4, [side[2]] * 4, [back[1]] * 4, [attack[0], with_pointed_end(attack[1], 8), *attack[2:]]


class ForestElder(Lord):
    STILL = "forest_elder"
    MIDDLE = {"down": 37.0, "right": 27.0, "up": 33.0}
    ATTACK_MIDDLE = (37.0, 24.0, 21.0, 27.0)
    ATTACK = (0, 0, 0, 0, 1, 1, 2, 3)
    LOOKS_AHEAD = True


class EvilTree(Lord):
    STILL = "evil_tree"
    MIDDLE = {"down": 38.0, "right": 33.0, "up": 37.0}
    ATTACK_MIDDLE = (37.0, 30.0, 33.0, 34.0)
    ATTACK = (0, 0, 0, 0, 1, 2, 2, 3)
    HOVER, SWAY = 0, 2.5
    LOOKS_AHEAD = True
    EYES = (24, 52, 36, 46)  # left, right, bottom and top of the eyes seen from the front

    @classmethod
    def repaired(cls, front, side, back, attack):
        # The eyes are red in the first drawings and white in the others.
        left, right, low, high = cls.EYES
        eyes = front[0].crop((left, front[0].height - high, right, front[0].height - low))
        for image in front[1:]:
            image.paste(eyes, (left, image.height - high))
        return front, [side[0], side[1]] * 2, back, attack
