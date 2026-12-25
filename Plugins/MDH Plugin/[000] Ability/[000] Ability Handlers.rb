Console.echo_warn("LOADING: MyAbilities.rb")

#===============================================================================
# Ability: FIVEMAGICS
# Poison, Psychic, Ghost, Fire, and Electric moves deal 1.2x damage.
#===============================================================================

Battle::AbilityEffects::DamageCalcFromUser.add(:FIVEMAGICS,
  proc { |ability, user, target, move, mults, power, type|
    next unless move.damagingMove?
    next unless [:POISON, :PSYCHIC, :GHOST, :FIRE, :ELECTRIC].include?(type)
    battle = user.battle
    battle.pbShowAbilitySplash(user)
    mults[:final_damage_multiplier] *= 1.2
    battle.pbDisplay(_INTL("{1} has mastered the five magics!", user.pbThis))
    battle.pbHideAbilitySplash(user)
  }
)

#===============================================================================
# Ability: TRUEEMBRACE
# Powers up fairy & psychic type moves, also gives a 10% damage reduction.
#===============================================================================

# 1.2x damage for the user's Psychic and fairy moves
Battle::AbilityEffects::DamageCalcFromUser.add(:TRUEEMBRACE,
  proc { |ability, user, target, move, mults, power, type|
    next if !move.damagingMove?
    next unless [:PSYCHIC, :FAIRY].include?(type)
    mults[:final_damage_multiplier] *= 1.2
  }
)

# 10% damage resistance 
Battle::AbilityEffects::DamageCalcFromTarget.add(:TRUEEMBRACE,
  proc { |ability, user, target, move, mults, power, type|
    next unless move.damagingMove?
    mults[:final_damage_multiplier] *= 0.9
  }
)

#===============================================================================
# Ability: KITSUNECROSS
# Boosts the Pokémon's evasion in the sun. Powers up fire & ghost type moves.
#===============================================================================

Battle::AbilityEffects::AccuracyCalcFromTarget.add(:KITSUNECROSS,
  proc { |ability, mods, user, target, move, type|
    if [:Sun, :HarshSun].include?(target.effectiveWeather)
      mods[:evasion_multiplier] *= 1.25
    end
  }
)

Battle::AbilityEffects::DamageCalcFromUser.add(:KITSUNECROSS,
  proc { |ability, user, target, move, mults, power, type|
    next unless move.damagingMove?
    next unless [:FIRE, :GHOST].include?(type)
    mults[:final_damage_multiplier] *= 1.2
  }
)

#===============================================================================
# Ability: DEVIOUSLICK
# Boosts the Pokémon's evasion on super-effective attacks
#===============================================================================

Battle::AbilityEffects::OnDealingHit.add(:DEVIOUSLICK,
  proc { |ability, user, target, move, battle|
    next if !move.damagingMove?
    next if target.damageState.hpLost <= 0
    next if user.statStageAtMax?(:EVASION)
    next if !Effectiveness.super_effective?(target.damageState.typeMod)
    user.pbRaiseStatStageByAbility(:EVASION, 1, user)
  }
)

#===============================================================================
# Ability: TREBLECLEF
# Changes the user's Sound-Based moves into the Flying-Type.
#===============================================================================

Battle::AbilityEffects::ModifyMoveBaseType.add(:TREBLECLEF,
  proc { |ability, user, move, type|
    next :FLYING if GameData::Type.exists?(:FLYING) && move.soundMove?
  }
)

#===============================================================================
# Ability: ICEFORCE
# Increases Special Attack in Hail.
#===============================================================================

Battle::AbilityEffects::DamageCalcFromUser.add(:ICEFORCE,
  proc { |ability, user, target, move, mults, power, type|
    if move.specialMove? && [:Hail, :Snow].include?(user.effectiveWeather)
      mults[:attack_multiplier] *= 1.5
    end
  }
)

Battle::AbilityEffects::EndOfRoundWeather.add(:ICEFORCE,
  proc { |ability, weather, battler, battle|
    next if ![:Hail, :Snow].include?(weather)
    next if !battler.takesIndirectDamage?
    battle.pbShowAbilitySplash(battler)
    battle.scene.pbDamageAnimation(battler)
    battler.pbReduceHP(battler.totalhp / 8, false)
    battle.pbDisplay(_INTL("{1} was hurt by the Bitter Cold!", battler.pbThis))
    battle.pbHideAbilitySplash(battler)
    battler.pbItemHPHealCheck
  }
)

#===============================================================================
# Dual Wield
# Ceruledge, Lopunny, [Blastoise (Please?)]
#===============================================================================
class Battle::Move
	alias mag_pbNumHits pbNumHits
	def pbNumHits(user, targets)
		mag_pbNumHits(user, targets)
		if user.hasActiveAbility?(:DUALWIELD) && pbDamagingMove? &&
			!chargingTurnMove? && targets.length == 1
        if slicingMove? || pulseMove?
        # Record that Parental Bond applies, to weaken the second attack
				user.effects[PBEffects::ParentalBond] = 3
				return 2
			end
		end
		# Encore
		if user.hasActiveAbility?(:ENCORE) && pbDamagingMove? &&
			!chargingTurnMove? && targets.length == 1
        if soundMove?
				# Record that Parental Bond applies, to weaken the second attack
				user.effects[PBEffects::ParentalBond] = 3
				return 2
			end
		end
		# One-Two
		if user.hasActiveAbility?(:ONETWO) && pbDamagingMove? &&
			!chargingTurnMove? && targets.length == 1
        if punchingMove?
				# Record that Parental Bond applies, to weaken the second attack
				user.effects[PBEffects::ParentalBond] = 3
				return 2
			end
		end
		return 1
	end
end

#===============================================================================
# Damage Armor!
#===============================================================================

class Battle::Move
  alias damagearmor_pbInflictHPDamage pbInflictHPDamage

  def pbInflictHPDamage(target)
    if !target.damageState.substitute &&
       target.damageState.hpLost > 0 &&
       target.hasActiveAbility?(:DAMAGEARMOR) &&
       target.form == 0 &&
       target.effects[PBEffects::DamageArmor] > 0

      damage = target.damageState.hpLost
      armor  = target.effects[PBEffects::DamageArmor]

      #-------------------------------------------------------------------------
      # Armor completely absorbs the hit
      #-------------------------------------------------------------------------
      if damage < armor
        target.effects[PBEffects::DamageArmor] -= damage
        target.damageState.hpLost = 0
        return
      end

      #-------------------------------------------------------------------------
      # Armor breaks
      #-------------------------------------------------------------------------
      remaining_damage = damage - armor

      target.effects[PBEffects::DamageArmor] = 0
      target.damageState.hpLost = remaining_damage

      @battle.pbShowAbilitySplash(target)

      target.pbChangeForm(
        1,
        _INTL("{1}'s armor broke!", target.pbThis)
      )

      @battle.pbHideAbilitySplash(target)

      return if remaining_damage <= 0
    end

    damagearmor_pbInflictHPDamage(target)
  end
end

Battle::AbilityEffects::OnSwitchIn.add(:DAMAGEARMOR,
  proc { |ability, battler, battle, switch_in|
    next if battler.form != 0
    battler.effects[PBEffects::DamageArmor] = (battler.totalhp * 0.2).round
  }
)

#===============================================================================
# PROTECTED IMPOSTER
#===============================================================================

Battle::AbilityEffects::DamageCalcFromTargetNonIgnorable.add(:SHELLFIGHT,
  proc { |ability, user, target, move, mults, power, type|
    if move.physicalMove? && user.form == 0 
      mults[:final_damage_multiplier] *= 0.5
    end
    if move.specialMove? && user.form == 1 
      mults[:final_damage_multiplier] *= 0.5
    end
  }
)

#===============================================================================
# Parasitic Love
#
# When this Pokemon damages a poisoned target:
# - Restores 1/16 of its maximum HP.
# - Raises whichever of Defense or Special Defense is currently lower by 1 stage.
# - If both stages are equal, raises whichever actual defensive stat is lower.
#===============================================================================

Battle::AbilityEffects::OnDealingHit.add(:PARASITICLOVE,
  proc { |ability, user, target, move, battle|
    next if target.damageState.calcDamage <= 0
    next if !target.poisoned?
    next if user.fainted?

    battle.pbShowAbilitySplash(user)

    #---------------------------------------------------------------------------
    # Restore HP
    #---------------------------------------------------------------------------
    if user.canHeal?
      heal_amount = (user.totalhp / 8.0).ceil
      user.pbRecoverHP(heal_amount)

      battle.pbDisplay(
        _INTL("{1} fed on the poison coursing through {2}!",
          user.pbThis, target.pbThis)
      )
    end

    #---------------------------------------------------------------------------
    # Determine which defensive stat needs repairing.
    #---------------------------------------------------------------------------

    def_stage  = user.stages[:DEFENSE]
    spdef_stage = user.stages[:SPECIAL_DEFENSE]

    stat_to_raise = nil

    if def_stage < spdef_stage
      stat_to_raise = :DEFENSE
    elsif spdef_stage < def_stage
      stat_to_raise = :SPECIAL_DEFENSE
    else
      # If their stages are equal, compare the actual stats.
      if user.defense < user.spdef
        stat_to_raise = :DEFENSE
      else
        stat_to_raise = :SPECIAL_DEFENSE
      end
    end

    #---------------------------------------------------------------------------
    # Repair the weaker defense.
    #---------------------------------------------------------------------------

    if user.pbCanRaiseStatStage?(stat_to_raise, user)
      user.pbRaiseStatStage(stat_to_raise, 1, user)
    end

    battle.pbHideAbilitySplash(user)
  }
)

#===============================================================================
# Mother's Influence
#
# When the user successfully uses a status move on a poisoned target:
# - Lowers the target's stronger offensive stat by 1 stage.
# - Raises the user's weaker defensive stat by 1 stage.
#
# If stages are tied, actual stats are compared instead.
#===============================================================================

Battle::AbilityEffects::OnDealingHit.add(:MOTHERSINFLUENCE,
  proc { |ability, user, target, move, battle|
    next if target.damageState.calcDamage <= 0
    next if !target.poisoned?
    next if user.fainted?
    
    battle.pbShowAbilitySplash(user)

    #=========================================================================
    # LOWER THE TARGET'S STRONGER OFFENSIVE STAT
    #=========================================================================

    atk_stage   = target.stages[:ATTACK]
    spatk_stage = target.stages[:SPECIAL_ATTACK]

    stat_to_lower = nil

    if atk_stage > spatk_stage
      stat_to_lower = :ATTACK
    elsif spatk_stage > atk_stage
      stat_to_lower = :SPECIAL_ATTACK
    else
      # If stages are equal, compare actual stats.
      if target.attack > target.spatk
        stat_to_lower = :ATTACK
      else
        stat_to_lower = :SPECIAL_ATTACK
      end
    end

    if target.pbCanLowerStatStage?(stat_to_lower, user)
      target.pbLowerStatStage(stat_to_lower, 1, user)
    end

    #=========================================================================
    # RAISE DAUGHTERBEAST'S WEAKER DEFENSIVE STAT
    #=========================================================================

    def_stage   = user.stages[:DEFENSE]
    spdef_stage = user.stages[:SPECIAL_DEFENSE]

    stat_to_raise = nil

    if def_stage < spdef_stage
      stat_to_raise = :DEFENSE
    elsif spdef_stage < def_stage
      stat_to_raise = :SPECIAL_DEFENSE
    else
      # If stages are equal, compare actual stats.
      if user.defense < user.spdef
        stat_to_raise = :DEFENSE
      else
        stat_to_raise = :SPECIAL_DEFENSE
      end
    end

    if user.pbCanRaiseStatStage?(stat_to_raise, user)
      user.pbRaiseStatStage(stat_to_raise, 1, user)
    end

    battle.pbHideAbilitySplash(user)
  }
)

#===============================================================================
# Glitch Adaptation
#
# When hit by a damaging move:
# - Physical move -> Defense +1
# - Special move  -> Special Defense +1
#===============================================================================

Battle::AbilityEffects::OnBeingHit.add(:GLITCHADAPTATION,
  proc { |ability, user, target, move, battle|
    next if target.fainted?
    next if target.damageState.calcDamage <= 0

    stat = nil

    if move.physicalMove?
      stat = :DEFENSE
    elsif move.specialMove?
      stat = :SPECIAL_DEFENSE
    end

    next if !stat
    next if !target.pbCanRaiseStatStage?(stat, target)

    battle.pbShowAbilitySplash(target)

    target.pbRaiseStatStage(stat, 1, target)

    battle.pbDisplay(
      _INTL("{1}'s corrupted data adapted to the attack!", target.pbThis)
    )

    battle.pbHideAbilitySplash(target)
  }
)

#===============================================================================
# Enrage
#
# While the user is locked into an Outrage-style rampage
# (Outrage, Petal Dance, Thrash, etc.), damage taken is reduced by 25%.
#===============================================================================
Battle::AbilityEffects::DamageCalcFromTarget.add(:ENRAGE,
  proc { |ability, user, target, move, multipliers, baseDmg, type|
    next if target.effects[PBEffects::Outrage] <= 0

    multipliers[:final_damage_multiplier] *= 0.75
  }
)

#===============================================================================
# EXECUTIONER
#
# If the user KOs a target with a Hyper Beam-style recharge move:
# - Cancels the recharge turn.
# - Raises the user's highest stat by 1 stage.
#
# If the move misses, fails, deals no damage, or doesn't KO:
# - Recharge happens normally.
#===============================================================================
Battle::AbilityEffects::OnEndOfUsingMove.add(:EXECUTIONER,
  proc { |ability, user, targets, move, battle|
    next if !user.is_a?(Battle::Battler)
    next if user.fainted?

    # Only moves that use Hyper Beam's recharge effect.
    next if move.function_code != "AttackAndSkipNextTurn"

    # Check whether this move actually KO'd something.
    num_fainted = 0

    targets.each do |target|
      next if !target
      num_fainted += 1 if target.damageState.fainted
    end

    # No KO = keep the normal recharge.
    next if num_fainted == 0

    #---------------------------------------------------------------------------
    # KO secured - remove recharge.
    #---------------------------------------------------------------------------
    user.effects[PBEffects::HyperBeam] = 0
    user.currentMove = nil

    battle.pbShowAbilitySplash(user)

    battle.pbDisplay(
      _INTL("{1} keeps its momentum after the knockout!", user.pbThis)
    )

    #---------------------------------------------------------------------------
    # Raise Attack and Speed by 1 stage.
    #---------------------------------------------------------------------------
    if user.pbCanRaiseStatStage?(:ATTACK, user)
      user.pbRaiseStatStage(:ATTACK, 1, user)
    end

    if user.pbCanRaiseStatStage?(:SPEED, user)
      user.pbRaiseStatStage(:SPEED, 1, user)
    end

    battle.pbHideAbilitySplash(user)
  }
)

#===============================================================================
# GUARDIANLINK (Braixen)
#
# While the Pokemon with this ability is on the field Braixen gains 25% DR.
#===============================================================================

Battle::AbilityEffects::DamageCalcFromTargetAlly.add(:GUARDIANLINK,
  proc { |ability, user, target, move, mults, power, type, ally|
    next if target.fainted?

    # Defines the ally you want protected
    next if !target.isSpecies?(:BRAIXENx)

    mults[:final_damage_multiplier] *= 0.75
  }
)

#===============================================================================
# HARDBODY
#
# Physical moves use the user's Defense instead of Attack.
#===============================================================================

class Battle::Move
  alias hardbody_pbGetAttackStats pbGetAttackStats

  def pbGetAttackStats(user, target)
    # If this is a physical move and the user has Iron Body,
    # use Defense instead of Attack.
    if physicalMove? && user.hasActiveAbility?(:HARDBODY)
      return user.defense,
             user.stages[:DEFENSE] + Battle::Battler::STAT_STAGE_MAXIMUM
    end

    return hardbody_pbGetAttackStats(user, target)
  end
end

#===============================================================================
# SCORCHING FANGS
# Biting moves deal 1.1x damage.
# If the target is burned, they deal 1.3x damage instead.
# Biting moves also have a 20% chance to burn.
#===============================================================================

Battle::AbilityEffects::DamageCalcFromUser.add(:SCORCHINGFANGS,
  proc { |ability, user, target, move, multipliers, baseDmg, type|
    next if !move.bitingMove?

    if target.burned?
      multipliers[:power_multiplier] *= 1.3
    else
      multipliers[:power_multiplier] *= 1.1
    end
  }
)

Battle::AbilityEffects::OnDealingHit.add(:SCORCHINGFANGS,
  proc { |ability, user, target, move, battle|
    next if !move.bitingMove?
    next if !move.damagingMove?
    next if target.fainted?
    next if target.burned?
    next if battle.pbRandom(100) >= 20

    if target.pbCanBurn?(user, false, move)
      battle.pbShowAbilitySplash(user)
      target.pbBurn(user)
      battle.pbHideAbilitySplash(user)
    end
  }
)

#===============================================
# Speed Force
# Damage increases based on how much faster
# the user is than the target.
#===============================================
Battle::AbilityEffects::DamageCalcFromUser.add(:SPEEDFORCE,
  proc { |ability, user, target, move, multipliers, baseDmg, type|
    next if !move.damagingMove?

    user_speed   = user.pbSpeed.to_f
    target_speed = target.pbSpeed.to_f

    next if user_speed <= target_speed

    speed_ratio = user_speed / target_speed

    # Every 100% faster gives +50% damage.
    # Maximum damage multiplier is 2x.
    damage_boost = 1.0 + ((speed_ratio - 1.0) * 0.5)
    damage_boost = [damage_boost, 2.0].min

    multipliers[:final_damage_multiplier] *= damage_boost
  }
)

#===============================================
# Dance Fever
# Dance moves deal 20% more damage.
# Dance moves have a 30% chance to confuse.
#===============================================

Battle::AbilityEffects::DamageCalcFromUser.add(:DANCEFEVER,
  proc { |ability, user, target, move, multipliers, baseDmg, type|
    next if !move.danceMove?
    next if !move.damagingMove?

    multipliers[:power_multiplier] *= 1.2
  }
)

# Damaging Dance moves
Battle::AbilityEffects::OnDealingHit.add(:DANCEFEVER,
  proc { |ability, user, target, move, battle|
    next if !move.danceMove?
    next if !move.damagingMove?
    next if target.fainted?
    next if battle.pbRandom(100) >= 30
    next if !target.pbCanConfuse?(user, false, move)

    battle.pbShowAbilitySplash(user)
    target.pbConfuse
    battle.pbHideAbilitySplash(user)
  }
)

# Non-damaging Dance moves
Battle::AbilityEffects::OnEndOfUsingMove.add(:DANCEFEVER,
  proc { |ability, user, targets, move, battle|
    next if user.fainted?
    next if !move.danceMove?
    next if move.damagingMove?
    next if battle.pbRandom(100) >= 30

    target = user.pbDirectOpposing(true)
    next if !target
    next if target.fainted?
    next if !target.pbCanConfuse?(user, false, move)

    battle.pbShowAbilitySplash(user)
    target.pbConfuse
    battle.pbHideAbilitySplash(user)
  }
)

#===============================================================================
# EX Super Luck
# Reveals the held items of opposing Pokemon when the user enters battle.
# Wild held-item odds are handled in Overworld_WildEncounters.
#===============================================================================
Battle::AbilityEffects::OnSwitchIn.add(:EXSUPERLUCK,
  proc { |ability, battler, battle, switch_in|
    next if !battler.pbOwnedByPlayer?
    foes = battle.allOtherSideBattlers(battler.index)
    next if foes.empty?
    battle.pbShowAbilitySplash(battler)
    foes.each do |foe|
      if foe.item
        battle.pbDisplay(_INTL("{1}'s held item: {2}!", foe.pbThis, foe.itemName))
      else
        battle.pbDisplay(_INTL("{1} isn't holding an item.", foe.pbThis))
      end
    end
    battle.pbHideAbilitySplash(battler)
  }
)
