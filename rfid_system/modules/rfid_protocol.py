#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
FM-50X UHF RFID 리더기 통신 프로토콜 모듈
작성일: 2026-05-28
역할: ASCII 기반 통신 프레임 생성 및 태그 데이터 파싱

[FM-50X 프로토콜 특징]
  - 명령어: 'V' (Version), 'S' (Reader ID), 'U' (Inventory), 'Q' (Single Read) 등 ASCII 문자
  - 종료 문자: \r\n (CRLF)
  - 응답 형식: \n[CMD][DATA]\r\n
"""

class RFIDProtocol:
    # FM-50X ASCII 명령어
    CMD_GET_MODULE_INFO = 'V'      # 기존 CMD_GET_MODULE_INFO 대응 (Version)
    CMD_GET_READER_ID = 'S'        # 리더기 고유 ID 조회
    CMD_MULTI_INVENTORY = 'U'      # 다중 태그 스캔 (Continuous)
    CMD_SINGLE_INVENTORY = 'Q'     # 단일 태그 스캔
    CMD_STOP_MULTI = 'U'           # 다중 스캔 중지 (FM-50X는 보통 같은 명령어로 토글 또는 중지)
    
    # 출력 파워 설정 (추정값, 추후 확인 필요)
    CMD_SET_PA_POWER = 'N'         
    CMD_GET_PA_POWER = 'G'

    @classmethod
    def build_frame(cls, command, payload="", frame_type=None) -> bytes:
        """FM-50X용 ASCII 명령어 프레임 생성"""
        # command가 정수(기존 코드 호환)인 경우 문자로 변환 시도
        if isinstance(command, int):
            # 기존 코드의 0x03, 0x22, 0x27 등을 FM-50X 문자로 매핑
            mapping = {
                0x03: 'V',
                0x22: 'Q',
                0x27: 'U',
                0x28: 'U',
                0xB6: 'N',
                0xB7: 'G'
            }
            command = mapping.get(command, 'V')
            
        # payload가 bytes인 경우 hex string으로 변환
        if isinstance(payload, bytes):
            payload = payload.hex().upper()
            
        return f"{command}{payload}\r\n".encode('ascii')

    @classmethod
    def split_frames(cls, raw_data: bytes):
        """
        수신된 바이너리 데이터에서 \r\n 기준으로 프레임을 분리하여 추출합니다.
        Returns: [(frame_type, command, payload), ...]
        """
        frames = []
        # \r\n으로 분리
        lines = raw_data.split(b'\r\n')
        for line in lines:
            if not line: continue
            
            # 선행 \n 제거
            clean_line = line.lstrip(b'\n')
            if not clean_line: continue
            
            try:
                cmd_char = chr(clean_line[0])
                payload = clean_line[1:].decode('ascii', errors='ignore')
                # 기존 코드와의 호환성을 위해 (type, cmd, payload) 튜플 반환
                # FM-50X는 type 구분이 명확하지 않으므로 0으로 채움
                frames.append((0, cmd_char, payload))
            except Exception:
                continue
        return frames

    @classmethod
    def parse_tag_data(cls, payload: str):
        """
        FM-50X 인벤토리 페이로드에서 EPC를 추출합니다.
        Payload 형식: <PC(4)><EPC><CRC(4)>
        """
        try:
            if len(payload) < 8:
                return None
            
            # PC(Protocol Control) 필드 분석하여 EPC 길이 계산
            pc_hex = payload[0:4]
            pc_int = int(pc_hex, 16)
            epc_len_words = (pc_int >> 11) & 0x1F
            epc_len_chars = epc_len_words * 4
            
            epc = payload[4:4+epc_len_chars]
            return epc.upper()
        except Exception:
            return None

    @classmethod
    def build_set_power_frame(cls, dbm: float) -> bytes:
        """
        출력 파워 설정 프레임 생성.
        FM-50X ASCII: N[값]\r\n
        예: 25dBm -> N25\r\n (최대 30dBm)
        """
        # FM-50X는 모듈에 따라 최대 25~30dBm 지원
        val = int(max(0, min(30, dbm)))
        return cls.build_frame('N', str(val))

if __name__ == "__main__":
    # 테스트 코드
    frame = RFIDProtocol.build_frame(RFIDProtocol.CMD_MULTI_INVENTORY)
    print(f"송신 프레임 (Multi Inventory): {frame}")
    
    # 태그 데이터 파싱 테스트
    sample_payload = "3000E28068940000502A3CE5FCA98EA8"
    epc = RFIDProtocol.parse_tag_data(sample_payload)
    print(f"파싱된 EPC: {epc}")

