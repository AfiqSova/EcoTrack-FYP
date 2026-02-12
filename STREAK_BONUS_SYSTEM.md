# Streak Bonus System

## Overview
Users now earn **bonus points** for maintaining disposal streaks. The longer the streak, the bigger the reward!

## Bonus Milestones

| Streak Length | Bonus Points | Total Regular Points (at milestone) |
|---------------|--------------|-------------------------------------|
| 7 days        | +50 points   | ~105 pts (7 × 15pts) |
| 14 days       | +100 points  | ~210 pts (14 × 15pts) |
| 30 days       | +300 points  | ~450 pts (30 × 15pts) |

## How It Works

### 1. Streak Calculation
- A streak is **consecutive days** with at least one disposal
- Counts backwards from today/yesterday
- Breaks if a day is skipped

Example:
- Day 1: Disposal ✓
- Day 2: Disposal ✓
- Day 3: No disposal ✗ (streak resets to 0)
- Day 4: Disposal ✓ (streak = 1)

### 2. Bonus Award Process
After each disposal:
1. Calculate current streak
2. Check if it matches a milestone (7, 14, or 30 days)
3. Verify bonus hasn't been awarded yet for this milestone
4. Award bonus points
5. Mark milestone as completed
6. Show celebration dialog

### 3. Preventing Duplicate Awards
- Each milestone is tracked in user document: `streakBonusesAwarded: [7, 14, 30]`
- Once awarded, that specific milestone won't award again
- If streak breaks and user rebuilds to 7 days, they WON'T get the 7-day bonus again
- This encourages maintaining long streaks

## User Experience

### Regular Disposal
1. Scan QR code
2. Select bin type
3. Follow 3-step instructions
4. See success dialog with points earned

### Milestone Disposal
1. Scan QR code
2. Select bin type
3. Follow 3-step instructions
4. **🎉 See STREAK BONUS dialog first** (with fire emoji and bonus points)
5. Tap "Awesome!" button
6. See regular success dialog

### Streak Bonus Dialog Features
- **Red/orange gradient** background (fire theme)
- **Fire icon** (🔥)
- Shows streak days count
- Shows bonus points earned
- Celebratory message
- Large "Awesome!" button

## Implementation Details

### Code Location
File: `lib/scan_qr_screen.dart`

### Key Methods

**`_getCurrentStreak(String userId)`**
- Fetches user's disposals ordered by timestamp
- Counts consecutive daily disposals
- Returns current streak count

**`_checkStreakBonus(String userId)`**
- Gets current streak
- Checks if it's a milestone (7, 14, 30)
- Verifies milestone not already awarded
- Awards bonus points via `UserService().addPoints()`
- Updates `streakBonusesAwarded` array
- Returns bonus info or null

**`_showStreakBonusDialog(int streakDays, int bonusPoints)`**
- Displays celebration dialog
- Shows fire icon, streak count, bonus points
- User taps "Awesome!" to continue

### Firebase Structure

**Firestore - users collection:**
```json
{
  "userId": "abc123",
  "pointsMonthly": 250,
  "pointsTotal": 1500,
  "streakBonusesAwarded": [7, 14],  // NEW FIELD
  "name": "John Doe",
  "email": "john@example.com"
}
```

**Firestore - disposals collection** (unchanged):
```json
{
  "userId": "abc123",
  "binId": "bin_001",
  "itemType": "recyclable",
  "timestamp": "2026-01-08T10:30:00Z",
  "points": 15,
  "source": "manual_app"
}
```

## Testing Checklist

- [ ] Make 7 consecutive daily disposals
- [ ] Verify streak bonus dialog appears on day 7
- [ ] Check user document for `streakBonusesAwarded: [7]`
- [ ] Make disposal on day 8 - should NOT show bonus
- [ ] Continue to day 14 - should show 14-day bonus
- [ ] Skip a day, rebuild streak - should NOT re-award 7-day bonus
- [ ] Reach 30 days - should show 30-day bonus

## Future Enhancements (Optional)

### Ideas for expanding the system:
1. **Recurring bonuses**: Allow re-earning after streak breaks
2. **Streak display**: Show current streak on home screen (already implemented)
3. **Leaderboard**: Add streak-based ranking
4. **Badges**: Award visual badges for milestones
5. **Push notifications**: "Don't break your 15-day streak!"
6. **Higher milestones**: 60 days (+500pts), 90 days (+1000pts)
7. **Multipliers**: Active streaks multiply disposal points (e.g., 7+ days = 1.5x)

## Benefits

### For Users
- **Motivation** to recycle daily
- **Rewards** for consistency
- **Gamification** makes recycling fun
- **Progress tracking** via streak count

### For Environment
- Increased disposal frequency
- Higher user engagement
- Better recycling habits
- Long-term behavior change

## Notes
- Streak calculation happens after each disposal
- Bonus check is lightweight (only at milestones)
- One-time awards prevent farming
- Streak persists across app restarts (stored in Firestore)
