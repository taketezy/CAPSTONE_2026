#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Schedule Manager
Created: 2026-05-10
Role: Caches Firebase schedule data (calendar, categories) to local JSON and monitors time-based events.
"""

import json
import os
import datetime
import threading
import time
from utils.logger import setup_logger

logger = setup_logger(__name__)

class ScheduleManager:
    def __init__(self, json_path='local_schedule.json'):
        self.json_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', json_path)
        self.schedule_data = self._load_local_json()
        self.expected_tags = []  
        self.mode_trigger_callback = None
        self.is_monitoring = True
        
    def _load_local_json(self):
        """Load local JSON file"""
        if os.path.exists(self.json_path):
            try:
                with open(self.json_path, 'r', encoding='utf-8') as f:
                    return json.load(f)
            except Exception as e:
                print(f"[Schedule] JSON load failed: {e}")
        return {"calendar": {}, "categories": {}}

    def save_schedule(self, calendar=None, categories=None):
        """Save data received from Firebase locally"""
        if calendar is not None:
            self.schedule_data["calendar"] = calendar
        if categories is not None:
            self.schedule_data["categories"] = categories
            
        try:
            with open(self.json_path, 'w', encoding='utf-8') as f:
                json.dump(self.schedule_data, f, indent=4, ensure_ascii=False, default=str)
            print(f"[Schedule] Local schedule updated: {self.json_path}")
        except Exception as e:
            print(f"[Schedule] Local save failed: {e}")

    def get_expected_tags_for_now(self):
        """Extract required TagID list separated by Essential and Category based on current date and time"""
        now = datetime.datetime.now()
        date_str = now.strftime("%Y-%m-%d")
        day_of_week_int = now.weekday() # 0: Monday, 6: Sunday
        time_str = now.strftime("%H:%M")
        
        essential_tags = set()
        category_tags = set()
        active_categories = []
        active_calendars = []
        
        cats = self.schedule_data.get("categories", {})
        for cat_name, info in cats.items():
            if not info.get("isActive", False):
                continue
            
            # 1. Special case: Essential Category (Always active if isActive is True)
            if cat_name.lower() == "essential":
                essential_tags.update(info.get("tags", []))
                continue
                
            # 2. Check repeating category schedule
            days = info.get("days", [])
            start_time = info.get("startTime", "")
            end_time = info.get("endTime", "")
            spec_date = info.get("date", "")
            
            is_date_match = (spec_date == date_str)
            is_time_match = (day_of_week_int in days and start_time <= time_str <= end_time)

            if is_date_match or is_time_match:
                category_tags.update(info.get("tags", []))
                active_categories.append(cat_name)
        
        # 3. Check specific calendar schedule (Firestore-based)
        cal_items = self.schedule_data.get("calendar", {})
        for event_name, info in cal_items.items():
            cal_date = info.get("calendarDate", "")
            if cal_date != date_str:
                continue
                
            start_time = info.get("startTime", "")
            if not start_time:
                start_time = "00:00"
                
            end_time = info.get("endTime", "")
            if not end_time:
                end_time = "23:59"
            
            # Check if current time is within the start and end time range
            if start_time <= time_str <= end_time:
                category_tags.update(info.get("tags", []))
                active_calendars.append(event_name)
                
        return list(essential_tags), list(category_tags), active_categories, active_calendars

    def set_trigger_callback(self, callback):
        """Register callback to switch to detection mode at specific time"""
        self.mode_trigger_callback = callback

    def stop(self):
        """Stop time monitoring loop"""
        self.is_monitoring = False
        print("[Schedule] Monitoring stop requested")

    def monitor_time_loop(self):
        """Check time every minute to trigger detection mode"""
        print("[Schedule] Time-based monitoring started...")
        while self.is_monitoring:
            essentials, categories, active_cats, active_cals = self.get_expected_tags_for_now()
            if (active_cats or active_cals) and self.mode_trigger_callback:
                logger.info(f"Schedule Triggered! Active: {active_cats + active_cals}")
                self.mode_trigger_callback("detection")

            for _ in range(60):
                if not self.is_monitoring:
                    break
                time.sleep(1)
        print("[Schedule] Monitoring loop terminated")

if __name__ == "__main__":
    # 단독 테스트
    sm = ScheduleManager()
    print(f"현재 필요한 물품: {sm.get_expected_tags_for_now()}")
