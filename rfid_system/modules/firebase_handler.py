#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Firebase Communication Handler (Firebase Handler - Live Sync Supported)
Created: 2026-05-12
Role: Dual-support for Realtime Database (System Control) and Firestore (Item Inventory).
"""

import os
import json
import firebase_admin
from firebase_admin import credentials, db, firestore
from utils.logger import setup_logger

logger = setup_logger(__name__)

class FirebaseHandler:
    def __init__(self, cred_filename='capstone-cb429-firebase-adminsdk-fbsvc-766ca694be.json'):
        self.is_connected = False
        self.mode_callback = None
        self.schedule_mgr = None  
        self.firestore_db = None
        self.name_to_id_map = {} # {item_name: tag_id}
        self.inventory_map = {} # {tag_id: item_name}
        
        # ⭐ [추가] Firebase 데이터(물품, 카테고리, 캘린더) 변경 시 메인 화면을 갱신하기 위한 콜백 변수
        self.data_changed_callback = None
        
        # Listeners tracking for clean shutdown
        self._rtdb_listeners = []
        self._firestore_watches = []
        
        # Set paths
        current_dir = os.path.dirname(os.path.abspath(__file__))
        self.root_dir = os.path.dirname(current_dir)
        self.cred_path = os.path.join(self.root_dir, cred_filename)
        self.local_inv_path = os.path.join(self.root_dir, 'local_inventory.json')
        
        # Load local inventory if exists
        self._load_local_inventory()
        
        try:
            if os.path.exists(self.cred_path):
                self.cred = credentials.Certificate(self.cred_path)

                # 1. Initialize Realtime Database
                if not firebase_admin._apps:
                    firebase_admin.initialize_app(self.cred, {
                        'databaseURL': 'https://capstone-cb429-default-rtdb.firebaseio.com/'
                    })
                    logger.info(f"Firebase RTDB initialized: {cred_filename}")
                else:
                    logger.info(f"Reusing existing Firebase app.")

                # 2. Initialize Firestore
                self.firestore_db = firestore.client()
                logger.info("Firestore client initialized.")
                
                self.is_connected = True
            else:
                logger.error(f"Credentials file not found: {self.cred_path}")
        except Exception as e:
            logger.error(f"Firebase initialization failed: {e}")

    def _load_local_inventory(self):
        """Load inventory from local JSON file. 
        Format: {"item_name": "tag_id"}
        """
        try:
            if os.path.exists(self.local_inv_path):
                with open(self.local_inv_path, 'r', encoding='utf-8') as f:
                    self.name_to_id_map = json.load(f)
                    self.inventory_map = {tid: name for name, tid in self.name_to_id_map.items()}
                logger.info(f"Loaded {len(self.name_to_id_map)} items from local inventory.")
        except Exception as e:
            logger.error(f"Failed to load local inventory: {e}")
            self.name_to_id_map = {}

    def _save_local_inventory(self, data):
        """Save inventory to local JSON file.
        data: {"item_name": "tag_id"}
        """
        try:
            with open(self.local_inv_path, 'w', encoding='utf-8') as f:
                json.dump(data, f, ensure_ascii=False, indent=2)
            logger.info("Local inventory updated.")
        except Exception as e:
            logger.error(f"Failed to save local inventory: {e}")

    def set_mode_callback(self, callback):
        self.mode_callback = callback

    def set_schedule_manager(self, mgr):
        self.schedule_mgr = mgr

    # ⭐ [추가] 메인 오케스트레이터로부터 실시간 데이터 동기화 함수를 주입받는 메서드
    def set_data_changed_callback(self, callback):
        """Set callback to notify main app when firestore data changes"""
        self.data_changed_callback = callback

    def _resolve_tags_to_epc(self, tag_names):
        """Convert item names to actual EPC tag IDs using name_to_id_map."""
        resolved = []
        for name in tag_names:
            epc = self.name_to_id_map.get(name)
            if epc:
                resolved.append(epc)
            elif len(name) >= 8 and all(c in '0123456789ABCDEFabcdef' for c in name):
                resolved.append(name.upper())
            else:
                logger.warning(f"[Resolve] Item name '{name}' not found in local_inventory.json. Please register it first.")
                resolved.append(name) 
        return resolved

    def _sync_inventory_now(self):
        """Synchronously fetch and save inventory from Firestore 'All' collection"""
        try:
            docs = list(self.firestore_db.collection('All').stream())
            new_inv = {} 
            for doc in docs:
                data = doc.to_dict()
                tag_id = data.get('tag_id') or data.get('tagID')
                if tag_id:
                    new_inv[doc.id] = tag_id
            
            self.name_to_id_map = new_inv
            self.inventory_map = {tid: name for name, tid in new_inv.items()}
            
            self._save_local_inventory(new_inv)
            logger.info(f"[Sync] Inventory loaded from Firestore: {len(self.name_to_id_map)} items.")
        except Exception as e:
            logger.error(f"[Sync] Failed to sync inventory: {e}")

    def _sanitize_data(self, data):
        if isinstance(data, dict):
            return {k: self._sanitize_data(v) for k, v in data.items()}
        elif isinstance(data, list):
            return [self._sanitize_data(v) for v in data]
        elif hasattr(data, 'isoformat'): 
            return data.isoformat()
        else:
            return data

    def _sync_categories_now(self):
        """Synchronously fetch categories from Firestore and resolve tag names to EPC IDs"""
        try:
            docs = list(self.firestore_db.collection('categories').stream())
            new_cats = {}
            for doc in docs:
                cat_data = doc.to_dict()
                raw_tags = cat_data.get('tags', [])
                cat_data['tags'] = self._resolve_tags_to_epc(raw_tags)
                if 'isActive' not in cat_data:
                    cat_data['isActive'] = True
                
                new_cats[doc.id] = self._sanitize_data(cat_data)

            if self.schedule_mgr:
                self.schedule_mgr.save_schedule(categories=new_cats)
            logger.info(f"[Sync] Categories loaded from Firestore: {len(new_cats)} items.")
        except Exception as e:
            logger.error(f"[Sync] Failed to sync categories: {e}")

    def stop(self):
        """Stop all Firebase listeners and watches"""
        logger.info("[Firebase] Shutting down listeners...")
        for listener in self._rtdb_listeners:
            try: listener.close()
            except: pass
        self._rtdb_listeners.clear()
        
        for watch in self._firestore_watches:
            try: watch.unsubscribe()
            except: pass
        self._firestore_watches.clear()
        logger.info("[Firebase] All listeners stopped.")

    def listen_to_all(self):
        """Start monitoring Realtime DB and Firestore collections"""
        if self.is_connected:
            print("[Firebase] Starting real-time listeners...")
            try:
                # 0. Immediately sync inventory then categories (synchronous, order matters)
                self._sync_inventory_now()
                self._sync_categories_now()
                self._sync_calendar_now()

                # 2. Firestore Listeners
                self._firestore_watches.append(self.firestore_db.collection('All').on_snapshot(self._on_inventory_update))
                self._firestore_watches.append(self.firestore_db.collection('categories').on_snapshot(self._on_firestore_categories_update))
                self._firestore_watches.append(self.firestore_db.collection('calendar').on_snapshot(self._on_firestore_calendar_update))
                self._firestore_watches.append(self.firestore_db.collection('system_control').document('rpi_01').on_snapshot(self._on_firestore_mode_change))
            except Exception as e:
                logger.error(f"Firebase Listener error: {e}")
        else:
            print("[Firebase] Simulation mode active.")

    def _sync_calendar_now(self):
        """Synchronously fetch calendar from Firestore and resolve tag names to EPC IDs"""
        try:
            docs = list(self.firestore_db.collection('calendar').stream())
            new_cal = {}
            for doc in docs:
                cal_data = doc.to_dict()
                raw_tags = cal_data.get('tags', [])
                cal_data['tags'] = self._resolve_tags_to_epc(raw_tags)
                new_cal[doc.id] = self._sanitize_data(cal_data)
            
            if self.schedule_mgr:
                self.schedule_mgr.save_schedule(calendar=new_cal)
            logger.info(f"[Sync] Calendar loaded from Firestore: {len(new_cal)} items.")
        except Exception as e:
            logger.error(f"[Sync] Failed to sync calendar: {e}")

    def _on_firestore_calendar_update(self, col_snapshot, changes, read_time):
        """Callback when Firestore 'calendar' collection changes"""
        try:
            new_cal = {}
            for doc in col_snapshot:
                cal_data = doc.to_dict()
                raw_tags = cal_data.get('tags', [])
                cal_data['tags'] = self._resolve_tags_to_epc(raw_tags)
                new_cal[doc.id] = self._sanitize_data(cal_data)
            
            if self.schedule_mgr:
                self.schedule_mgr.save_schedule(calendar=new_cal)
            logger.info(f"Firestore 'calendar' synced: {len(new_cal)} items.")
            
            # ⭐ [추가] 캘린더 변경 시 메인에 리얼타임 데이터 교체 신호 발생
            if self.data_changed_callback:
                self.data_changed_callback()
                
        except Exception as e:
            logger.error(f"[_on_firestore_calendar_update] Exception: {e}")

    def _on_firestore_categories_update(self, col_snapshot, changes, read_time):
        """Callback when Firestore 'categories' collection changes"""
        try:
            new_cats = {}
            for doc in col_snapshot:
                cat_data = doc.to_dict()
                raw_tags = cat_data.get('tags', [])
                cat_data['tags'] = self._resolve_tags_to_epc(raw_tags)
                if 'isActive' not in cat_data:
                    cat_data['isActive'] = True
                
                new_cats[doc.id] = self._sanitize_data(cat_data)
            
            if self.schedule_mgr:
                self.schedule_mgr.save_schedule(categories=new_cats)
            logger.info(f"Firestore 'categories' synced: {len(new_cats)} items.")
            
            # ⭐ [추가] 루틴 카테고리 설정 변경 시 메인 리얼타임 동기화 신호 발생
            if self.data_changed_callback:
                self.data_changed_callback()
                
        except Exception as e:
            logger.error(f"[_on_firestore_categories_update] Exception: {e}")

    def _on_inventory_update(self, col_snapshot, changes, read_time):
        """Callback when Firestore 'All' collection changes"""
        try:
            new_inv = {}
            for doc in col_snapshot:
                data = doc.to_dict()
                tag_id = data.get('tag_id') or data.get('tagID')
                if tag_id:
                    new_inv[doc.id] = tag_id 
            
            self.inventory_map = {tid: name for name, tid in new_inv.items()}
            self._save_local_inventory(new_inv)
            logger.info(f"Inventory synced: {len(self.inventory_map)} items.")
            
            # ⭐ [추가] 물품의 명칭이나 매핑 데이터가 실시간 수정된 경우에도 동기화 발생
            if self.data_changed_callback:
                self.data_changed_callback()
                
        except Exception as e:
            logger.error(f"[_on_inventory_update] Exception in snapshot callback: {e}")

    def _on_firestore_mode_change(self, doc_snapshot, changes, read_time):
        """Callback when Firestore 'system_control/rpi_01' document changes"""
        try:
            if doc_snapshot and len(doc_snapshot) > 0:
                snapshot = doc_snapshot[0]
                if snapshot.exists:
                    data = snapshot.to_dict()
                    new_mode = data.get('mode')
                    logger.info(f"[Firestore] Real-time data received: {data}")
                    if new_mode and self.mode_callback:
                        logger.info(f"[Firestore] Mode update triggered: {new_mode}")
                        self.mode_callback(new_mode)
                else:
                    logger.warning("[Firestore] Document 'system_control/rpi_01' does not exist!")
            else:
                logger.warning("[Firestore] Received empty snapshot for mode change.")
        except Exception as e:
            logger.error(f"[_on_firestore_mode_change] Exception: {e}")

    def _on_calendar_change(self, event):
        if self.schedule_mgr: self.schedule_mgr.save_schedule(calendar=event.data)

    def upload_new_tag(self, tag_id):
        """Register new tag to Firestore in system_control/Tag_ID document"""
        if not tag_id: return
            
        print(f"[Firebase] Uploading new tag to Firestore (system_control/Tag_ID/new): {tag_id}")
        if self.is_connected and self.firestore_db is not None:
            try:
                doc_ref = self.firestore_db.collection('system_control').document('Tag_ID')
                doc_ref.set({
                    'new': str(tag_id)
                }, merge=True)
                
                logger.info(f"Firestore registration complete: {tag_id}")
            except Exception as e:
                logger.error(f"Firestore upload failed: {e}")
        else:
            logger.error("Firebase/Firestore not connected. Cannot upload.")