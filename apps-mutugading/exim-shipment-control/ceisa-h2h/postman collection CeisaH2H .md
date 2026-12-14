{  
	"info": {  
		"\_postman\_id": "37928005-2116-4b17-93d5-749d2e2186e9",  
		"name": "CEISA 4.0 Host To Host",  
		"schema": "https\://schema.getpostman.com/json/collection/v2.1.0/collection.json",  
		"\_exporter\_id": "424626"  
	},  
	"item": \[  
		{  
			"name": "Status & Respon",  
			"item": \[  
				{  
					"name": "Status Respon By Nomor Aju",  
					"request": {  
						"method": "GET",  
						"header": \[\],  
						"url": {  
							"raw": "https\://apis-gw.beacukai.go.id/openapi/status/00003001234520210412300255",  
							"protocol": "https",  
							"host": \[  
								"apis-gw",  
								"beacukai",  
								"go",  
								"id"  
							\],  
							"path": \[  
								"openapi",  
								"status",  
								"00003001234520210412300255"  
							\]  
						}  
					},  
					"response": \[\]  
				},  
				{  
					"name": "Status Respon",  
					"request": {  
						"method": "GET",  
						"header": \[\],  
						"url": {  
							"raw": "https\://nlehub-dev.kemenkeu.go.id/openapi/status?idPerusahaan={npwpAnda}",  
							"protocol": "https",  
							"host": \[  
								"nlehub-dev",  
								"kemenkeu",  
								"go",  
								"id"  
							\],  
							"path": \[  
								"openapi",  
								"status"  
							\],  
							"query": \[  
								{  
									"key": "idPerusahaan",  
									"value": "{npwpAnda}"  
								}  
							\]  
						}  
					},  
					"response": \[\]  
				}  
			\]  
		},  
		{  
			"name": "Referensi",  
			"item": \[  
				{  
					"name": "Cek Kurs Berlaku",  
					"request": {  
						"auth": {  
							"type": "bearer",  
							"bearer": \[  
								{  
									"key": "token",  
									"value": "eyJhbGciOiJSUzI1NiIsInR5cCIgOiAiSldUIiwia2lkIiA6ICJySDN6VVB6ZGFqT2E4WEdQeVlsNVloaWRFblpFZ1hSVlVJc3BaSEthY0xVIn0.eyJleHAiOjE2NjE3MzkyMDUsImlhdCI6MTY2MTczODMwNSwianRpIjoiNWNkMzEwNTItOTEzOS00MDVhLTgzMzItNjZjOGY2ODAzNGM2IiwiaXNzIjoiaHR0cHM6Ly9iYy1zc28uYXBwcy5kZXYuY3VzdG9tcy5nby5pZC9hdXRoL3JlYWxtcy9tYXN0ZXIiLCJhdWQiOiJhY2NvdW50Iiwic3ViIjoiN2FlN2I5YTctZWVhNy00OGVkLTk1ZjgtYTczYWZiMDdmMTRkIiwidHlwIjoiQmVhcmVyIiwiYXpwIjoic21hcnRfY3VzdG9tIiwic2Vzc2lvbl9zdGF0ZSI6IjM4YWJjNWZjLTgyODUtNDllNS05YTlmLTkzNTlkNGQyODhhNSIsImFjciI6IjEiLCJhbGxvd2VkLW9yaWdpbnMiOlsiKiIsImh0dHA6Ly9sb2NhbGhvc3Q6MzAwMCJdLCJyZWFsbV9hY2Nlc3MiOnsicm9sZXMiOlsib2ZmbGluZV9hY2Nlc3MiLCJ1bWFfYXV0aG9yaXphdGlvbiJdfSwicmVzb3VyY2VfYWNjZXNzIjp7ImFjY291bnQiOnsicm9sZXMiOlsibWFuYWdlLWFjY291bnQiLCJtYW5hZ2UtYWNjb3VudC1saW5rcyIsInZpZXctcHJvZmlsZSJdfX0sInNjb3BlIjoib3BlbmlkIHByb2ZpbGUgZW1haWwgb2ZmbGluZV9hY2Nlc3MiLCJlbWFpbF92ZXJpZmllZCI6ZmFsc2UsImlkZW50aXRhcyI6IjEyMzQ1Njc4OTAxMjM0NSIsIm5hbWUiOiJPbmlyaW4iLCJwcmVmZXJyZWRfdXNlcm5hbWUiOiJ1c2VyZGVtb3NjcyIsImdpdmVuX25hbWUiOiJPbmlyaW4iLCJmYW1pbHlfbmFtZSI6IiIsImVtYWlsIjoib29va2VlZUBnbWFpbC5jb20ifQ.TGSeLEsFJh\_guj\_ONx3EkDQypthr87OnOCSk4XIfnMHi0tmp5qD37gf2llVCpesMyzwQc8d43qEWnPDdv1phy9KUdJ4kR2w0DGuonbVxj4KdF2fnG4bXFFEXAi6XNbPmXuQJCVppP-F6DryjX71pAnsX\_OOVV8YkY\_6wsknkDrceMqsCJiWIAH-1sd1ycmkqUyZeJUDe7c3\_DLWqGZg9myEclkOdktXzL0uQFBqswOPijQnllH5gIWYBdpkj\_cow\_pqrVFwusWOnSDDe7HzPcetM1IiZubuDEvwh\_lJUc7othumOtD8knVVB3uZnmLiIgwwKLrWSFT9vd12B3pnnbg",  
									"type": "string"  
								}  
							\]  
						},  
						"method": "GET",  
						"header": \[\],  
						"url": {  
							"raw": "https\://apisdev-gw.beacukai.go.id/openapi/kurs/USD",  
							"protocol": "https",  
							"host": \[  
								"nlehub-dev",  
								"kemenkeu",  
								"go",  
								"id"  
							\],  
							"path": \[  
								"openapi",  
								"referensi",  
								"kurs",  
								"USD"  
							\]  
						}  
					},  
					"response": \[\]  
				},  
				{  
					"name": "Cek Pos Tarif",  
					"request": {  
						"auth": {  
							"type": "bearer",  
							"bearer": \[  
								{  
									"key": "token",  
									"value": "eyJhbGciOiJSUzI1NiIsInR5cCIgOiAiSldUIiwia2lkIiA6ICJySDN6VVB6ZGFqT2E4WEdQeVlsNVloaWRFblpFZ1hSVlVJc3BaSEthY0xVIn0.eyJleHAiOjE2NDY2MzkyNTUsImlhdCI6MTY0NjYzNTY1NSwianRpIjoiYzA0ZDlmYzEtMTcyZC00Mzg2LTg4YmYtNzA4N2IzYmEzNzk5IiwiaXNzIjoiaHR0cDovL2FjY291bnQuYmVhY3VrYWkuZ28uaWQvYXV0aC9yZWFsbXMvbWFzdGVyIiwiYXVkIjoiYWNjb3VudCIsInN1YiI6IjEyNThlMmY3LWMxZTYtNDc5OS1iOTNhLWY3MmFlZTQ3Yjc0NSIsInR5cCI6IkJlYXJlciIsImF6cCI6InNtYXJ0X2N1c3RvbSIsInNlc3Npb25fc3RhdGUiOiI4NTcyMTkzYS03YzIyLTRlYzktYTBmMC01ZDk2OGU4OGEwZDIiLCJhY3IiOiIxIiwiYWxsb3dlZC1vcmlnaW5zIjpbIioiLCJodHRwOi8vbG9jYWxob3N0OjMwMDAiXSwicmVhbG1fYWNjZXNzIjp7InJvbGVzIjpbIm9mZmxpbmVfYWNjZXNzIiwidW1hX2F1dGhvcml6YXRpb24iXX0sInJlc291cmNlX2FjY2VzcyI6eyJhY2NvdW50Ijp7InJvbGVzIjpbIm1hbmFnZS1hY2NvdW50IiwibWFuYWdlLWFjY291bnQtbGlua3MiLCJ2aWV3LXByb2ZpbGUiXX19LCJzY29wZSI6Im9wZW5pZCBwcm9maWxlIGVtYWlsIG9mZmxpbmVfYWNjZXNzIiwiZW1haWxfdmVyaWZpZWQiOmZhbHNlLCJpZGVudGl0YXMiOiIwMTc2OTg2MjIwNzMwMDAiLCJuYW1lIjoiUmlhdSBQcmltYSBFbmVyZ2kiLCJwcmVmZXJyZWRfdXNlcm5hbWUiOiJwcmltYWVuZXJnaSIsImdpdmVuX25hbWUiOiJSaWF1IFByaW1hIEVuZXJnaSIsImZhbWlseV9uYW1lIjoiIiwiZW1haWwiOiJzYXJhbmFjZWlzaGE3QGdtYWlsLmNvbSJ9.JsFZpDh0\_TKyD-O5LVhFtu1irb5jQgZt07D\_iS3h\_qaVH5vRgI1Lg7xGQQmQvDXKgCYNrpAqTgYOjfM3CIvMCc-xs7EU3FGuhtYzpOPWN6n9soyonanPdDoodKQ8sDwUj2WK1WQ9xbhoiY7MT3xQ0uxudukQ-WfEtNHGCGTx68v2idetLd\_537q7X9z0tqfEMHmKWe4-YJf-lkWWw1UXIBERHk3xzfVNOo\_Jiy-d8kl685jbr\_U521CEn8wZfB40UgsE7bLce5o5boavT2Jl0ERh1CCVLLoLGO05rx0\_5tegfNBYxN3v8XiGnwTuodroAttmkNUdM0xMUf2T4HNTaQ",  
									"type": "string"  
								}  
							\]  
						},  
						"method": "GET",  
						"header": \[\],  
						"url": {  
							"raw": "https\://nlehub-dev.kemenkeu.go.id/openapi/tarif-hs?kodeHs=36069020\&tanggal=2022-07-20",  
							"protocol": "https",  
							"host": \[  
								"nlehub-dev",  
								"kemenkeu",  
								"go",  
								"id"  
							\],  
							"path": \[  
								"openapi",  
								"tarif-hs"  
							\],  
							"query": \[  
								{  
									"key": "kodeHs",  
									"value": "36069020"  
								},  
								{  
									"key": "tanggal",  
									"value": "2022-07-20"  
								}  
							\]  
						}  
					},  
					"response": \[\]  
				},  
				{  
					"name": "Cek Lartas",  
					"request": {  
						"auth": {  
							"type": "bearer",  
							"bearer": \[  
								{  
									"key": "token",  
									"value": "eyJhbGciOiJSUzI1NiIsInR5cCIgOiAiSldUIiwia2lkIiA6ICJySDN6VVB6ZGFqT2E4WEdQeVlsNVloaWRFblpFZ1hSVlVJc3BaSEthY0xVIn0.eyJleHAiOjE2NjE3NDA0NjAsImlhdCI6MTY2MTczOTU2MCwianRpIjoiZTRkMzJjYTktMTc3Ni00NjU4LWIxMTYtOThkOGI4ZDU0N2M5IiwiaXNzIjoiaHR0cHM6Ly9iYy1zc28uYXBwcy5kZXYuY3VzdG9tcy5nby5pZC9hdXRoL3JlYWxtcy9tYXN0ZXIiLCJhdWQiOiJhY2NvdW50Iiwic3ViIjoiN2FlN2I5YTctZWVhNy00OGVkLTk1ZjgtYTczYWZiMDdmMTRkIiwidHlwIjoiQmVhcmVyIiwiYXpwIjoic21hcnRfY3VzdG9tIiwic2Vzc2lvbl9zdGF0ZSI6IjllNWViMWVkLWQ1NmUtNDdkNC1hYWViLWYzZGFmMDJiZTI2ZiIsImFjciI6IjEiLCJhbGxvd2VkLW9yaWdpbnMiOlsiKiIsImh0dHA6Ly9sb2NhbGhvc3Q6MzAwMCJdLCJyZWFsbV9hY2Nlc3MiOnsicm9sZXMiOlsib2ZmbGluZV9hY2Nlc3MiLCJ1bWFfYXV0aG9yaXphdGlvbiJdfSwicmVzb3VyY2VfYWNjZXNzIjp7ImFjY291bnQiOnsicm9sZXMiOlsibWFuYWdlLWFjY291bnQiLCJtYW5hZ2UtYWNjb3VudC1saW5rcyIsInZpZXctcHJvZmlsZSJdfX0sInNjb3BlIjoib3BlbmlkIHByb2ZpbGUgZW1haWwgb2ZmbGluZV9hY2Nlc3MiLCJlbWFpbF92ZXJpZmllZCI6ZmFsc2UsImlkZW50aXRhcyI6IjEyMzQ1Njc4OTAxMjM0NSIsIm5hbWUiOiJPbmlyaW4iLCJwcmVmZXJyZWRfdXNlcm5hbWUiOiJ1c2VyZGVtb3NjcyIsImdpdmVuX25hbWUiOiJPbmlyaW4iLCJmYW1pbHlfbmFtZSI6IiIsImVtYWlsIjoib29va2VlZUBnbWFpbC5jb20ifQ.AxS230MYyr3GRWRtFyL2zujTUM0orfB0K3b\_xIhBsYFFVBTKY4p7872ET-vwEC1TEqRRjvc0B0UeFwJR-jcxQKPoKx1toA\_InGyxIv-afdVEu8ecYcUzAczE4-7bQn-kUypx\_LnQmWRndnCdbeA2hwsJgDn0vKsurkXZ5L1mKDS1mMot3ES7rDrOLUbvL34m-NwxX7gRUqUvVbyStoP\_uvt93llXh4HV7RwqCRMWY\_RcJiEtS7m4UwqIAnK-7HUAMJDkXGLJzYr4gDX5Ioqj3oxGDLNEu0\_bV84WPvlSXOUi\_5KHaN5H6-jka2CZXKF2QXbbc6QbIQLyP\_GUVJP4Dw",  
									"type": "string"  
								}  
							\]  
						},  
						"method": "GET",  
						"header": \[\],  
						"url": {  
							"raw": "https\://nlehub-dev.kemenkeu.go.id/openapi/hs-lartas?kodeHs=01012100",  
							"protocol": "https",  
							"host": \[  
								"nlehub-dev",  
								"kemenkeu",  
								"go",  
								"id"  
							\],  
							"path": \[  
								"openapi",  
								"hs-lartas"  
							\],  
							"query": \[  
								{  
									"key": "kodeHs",  
									"value": "01012100"  
								}  
							\]  
						}  
					},  
					"response": \[\]  
				},  
				{  
					"name": "Cek Manifes",  
					"request": {  
						"auth": {  
							"type": "bearer",  
							"bearer": \[  
								{  
									"key": "token",  
									"value": "eyJhbGciOiJSUzI1NiIsInR5cCIgOiAiSldUIiwia2lkIiA6ICJySDN6VVB6ZGFqT2E4WEdQeVlsNVloaWRFblpFZ1hSVlVJc3BaSEthY0xVIn0.eyJleHAiOjE2NjE3NjkwOTUsImlhdCI6MTY2MTc2NTQ5NSwianRpIjoiNmZlMGI3Y2UtYjU5NC00NzNiLThhODEtOTgwNjgyZDc1M2M1IiwiaXNzIjoiaHR0cDovL2FjY291bnQuYmVhY3VrYWkuZ28uaWQvYXV0aC9yZWFsbXMvbWFzdGVyIiwiYXVkIjoiYWNjb3VudCIsInN1YiI6IjdhZTdiOWE3LWVlYTctNDhlZC05NWY4LWE3M2FmYjA3ZjE0ZCIsInR5cCI6IkJlYXJlciIsImF6cCI6InNtYXJ0X2N1c3RvbSIsInNlc3Npb25fc3RhdGUiOiI5N2MzOGIzMi03YmE0LTQzMzctYTRlNS1mN2U0MDlmYmE0Y2MiLCJhY3IiOiIxIiwiYWxsb3dlZC1vcmlnaW5zIjpbIioiLCJodHRwOi8vbG9jYWxob3N0OjMwMDAiXSwicmVhbG1fYWNjZXNzIjp7InJvbGVzIjpbIm9mZmxpbmVfYWNjZXNzIiwidW1hX2F1dGhvcml6YXRpb24iXX0sInJlc291cmNlX2FjY2VzcyI6eyJhY2NvdW50Ijp7InJvbGVzIjpbIm1hbmFnZS1hY2NvdW50IiwibWFuYWdlLWFjY291bnQtbGlua3MiLCJ2aWV3LXByb2ZpbGUiXX19LCJzY29wZSI6Im9wZW5pZCBwcm9maWxlIGVtYWlsIG9mZmxpbmVfYWNjZXNzIiwiZW1haWxfdmVyaWZpZWQiOmZhbHNlLCJpZGVudGl0YXMiOiIxMjM0NTY3ODkwMTIzNDUiLCJuYW1lIjoiT25pcmluIiwicHJlZmVycmVkX3VzZXJuYW1lIjoidXNlcmRlbW9zY3MiLCJnaXZlbl9uYW1lIjoiT25pcmluIiwiZmFtaWx5X25hbWUiOiIiLCJlbWFpbCI6Im9vb2tlZWVAZ21haWwuY29tIn0.URXMg2JABpTDV9nPpJj-tMFkzjL2eknxYMXA8cQ0IFNVa7eHN80iUIaF4GJQIqB1j\_UV6pLEnZ0EfIjcp5un89wppvuDW-SWIIWHX-vBSJMj-3tlXAYogYNZagPtuG7zUeR78ncwSuVOObZ4KKHgmWpQxFSFT1IMD32wsm9AAGOXW\_YkP34bobBU1NgpWagdiwPP3rlBjX6t\_6jEFYp77BRLGrhvNA0R9EePcqO4mKaFNd\_Bm-Z59n7oQqbRjfd14lIRdXYqi3c6GMViiLfK47QD2UDX0dnL-ia9n2lCNXrb1Z6z\_lw1MA6QIbG7YsGXPS\_SaS7rdi3BN9y4x5nsQw",  
									"type": "string"  
								}  
							\]  
						},  
						"method": "GET",  
						"header": \[\],  
						"url": {  
							"raw": "https\://nlehub-dev.kemenkeu.go.id/openapi/manifes-bc11?noHostBl=AFW0232224\&tglHostBl=20-08-2022\&kodeKantor=040300\&nama=PT",  
							"protocol": "https",  
							"host": \[  
								"nlehub-dev",  
								"kemenkeu",  
								"go",  
								"id"  
							\],  
							"path": \[  
								"openapi",  
								"manifes-bc11"  
							\],  
							"query": \[  
								{  
									"key": "noHostBl",  
									"value": "AFW0232224"  
								},  
								{  
									"key": "tglHostBl",  
									"value": "20-08-2022"  
								},  
								{  
									"key": "kodeKantor",  
									"value": "040300"  
								},  
								{  
									"key": "nama",  
									"value": "PT"  
								}  
							\]  
						}  
					},  
					"response": \[\]  
				}  
			\]  
		},  
		{  
			"name": "Kirim Dokumen Pabean",  
			"item": \[  
				{  
					"name": "Kirim Dokumen BC 2.0 (Impor)",  
					"event": \[  
						{  
							"listen": "prerequest",  
							"script": {  
								"exec": \[  
									""  
								\],  
								"type": "text/javascript"  
							}  
						}  
					\],  
					"request": {  
						"auth": {  
							"type": "bearer",  
							"bearer": \[  
								{  
									"key": "token",  
									"value": "eyJhbGciOiJSUzI1NiIsInR5cCIgOiAiSldUIiwia2lkIiA6ICJySDN6VVB6ZGFqT2E4WEdQeVlsNVloaWRFblpFZ1hSVlVJc3BaSEthY0xVIn0.eyJleHAiOjE2MzA1NDY5NzgsImlhdCI6MTYzMDU0NjA3OCwianRpIjoiMWE2MDVlMzMtYTE3Mi00YWYwLWE1MzYtYThlZDgzN2FkNGZjIiwiaXNzIjoiaHR0cDovL2FjY291bnQuYmVhY3VrYWkuZ28uaWQvYXV0aC9yZWFsbXMvbWFzdGVyIiwiYXVkIjoiYWNjb3VudCIsInN1YiI6IjdhZTdiOWE3LWVlYTctNDhlZC05NWY4LWE3M2FmYjA3ZjE0ZCIsInR5cCI6IkJlYXJlciIsImF6cCI6InNtYXJ0X2N1c3RvbSIsInNlc3Npb25fc3RhdGUiOiI0YTAzMjQwYy1lYmVhLTRjMzgtYmY5NS1lYjkzNWFjNzI3NTgiLCJhY3IiOiIxIiwiYWxsb3dlZC1vcmlnaW5zIjpbIioiLCJodHRwOi8vbG9jYWxob3N0OjMwMDAiXSwicmVhbG1fYWNjZXNzIjp7InJvbGVzIjpbIm9mZmxpbmVfYWNjZXNzIiwidW1hX2F1dGhvcml6YXRpb24iXX0sInJlc291cmNlX2FjY2VzcyI6eyJhY2NvdW50Ijp7InJvbGVzIjpbIm1hbmFnZS1hY2NvdW50IiwibWFuYWdlLWFjY291bnQtbGlua3MiLCJ2aWV3LXByb2ZpbGUiXX19LCJzY29wZSI6Im9wZW5pZCBwcm9maWxlIGVtYWlsIG9mZmxpbmVfYWNjZXNzIiwiZW1haWxfdmVyaWZpZWQiOmZhbHNlLCJpZGVudGl0YXMiOiIxMjM0NTY3ODkwMTIzNDUiLCJuYW1lIjoiT25pcmluIiwicHJlZmVycmVkX3VzZXJuYW1lIjoidXNlcmRlbW9zY3MiLCJnaXZlbl9uYW1lIjoiT25pcmluIiwiZmFtaWx5X25hbWUiOiIiLCJlbWFpbCI6Im9vb2tlZWVAZ21haWwuY29tIn0.W42dGuInCLEDk3gO3eSP1iFMoJOrKg4\_TS6j\_M1d-6Cij2vLlnlDaDf5c6NQikn62G4DhoLT-uTH6MIu7scfheWnaLTwlBgCFq19J3tkCtUpm4aMQ-FDh5PTQ0NEthrlWiQBmQC0Jgf6\_hHSLuaO28ksxRoKrOq--LpmQyoGZBvTvJaQ05\_JJW4soGmwusJthGXjywKX3fTtgFxY3g3K-FdVAu6\_qxzPiWOOQeYDdZTOUMn-SF7pqGByJN4bPHDT6v0JUdpMUXn9xXUFQzpOYYWCBzhgzv8RM3-Lets7yV42FiUdlq7uSb-cl7YROhstBqQlKDRFI8p6UoIHDWn1lg",  
									"type": "string"  
								}  
							\]  
						},  
						"method": "POST",  
						"header": \[\],  
						"body": {  
							"mode": "raw",  
							"raw": "{\\"asalData\\":\\"S\\",\\"kodeDokumen\\":\\"20\\"}",  
							"options": {  
								"raw": {  
									"language": "json"  
								}  
							}  
						},  
						"url": {  
							"raw": "https\://nlehub-dev.kemenkeu.go.id/openapi/document",  
							"protocol": "https",  
							"host": \[  
								"nlehub-dev",  
								"kemenkeu",  
								"go",  
								"id"  
							\],  
							"path": \[  
								"openapi",  
								"document"  
							\]  
						}  
					},  
					"response": \[\]  
				},  
				{  
					"name": "Kirim Dokumen BC 3.0 (Ekspor)",  
					"event": \[  
						{  
							"listen": "prerequest",  
							"script": {  
								"exec": \[  
									""  
								\],  
								"type": "text/javascript"  
							}  
						}  
					\],  
					"request": {  
						"auth": {  
							"type": "bearer",  
							"bearer": \[  
								{  
									"key": "token",  
									"value": "eyJhbGciOiJSUzI1NiIsInR5cCIgOiAiSldUIiwia2lkIiA6ICJySDN6VVB6ZGFqT2E4WEdQeVlsNVloaWRFblpFZ1hSVlVJc3BaSEthY0xVIn0.eyJleHAiOjE2MzA1NDY5NzgsImlhdCI6MTYzMDU0NjA3OCwianRpIjoiMWE2MDVlMzMtYTE3Mi00YWYwLWE1MzYtYThlZDgzN2FkNGZjIiwiaXNzIjoiaHR0cDovL2FjY291bnQuYmVhY3VrYWkuZ28uaWQvYXV0aC9yZWFsbXMvbWFzdGVyIiwiYXVkIjoiYWNjb3VudCIsInN1YiI6IjdhZTdiOWE3LWVlYTctNDhlZC05NWY4LWE3M2FmYjA3ZjE0ZCIsInR5cCI6IkJlYXJlciIsImF6cCI6InNtYXJ0X2N1c3RvbSIsInNlc3Npb25fc3RhdGUiOiI0YTAzMjQwYy1lYmVhLTRjMzgtYmY5NS1lYjkzNWFjNzI3NTgiLCJhY3IiOiIxIiwiYWxsb3dlZC1vcmlnaW5zIjpbIioiLCJodHRwOi8vbG9jYWxob3N0OjMwMDAiXSwicmVhbG1fYWNjZXNzIjp7InJvbGVzIjpbIm9mZmxpbmVfYWNjZXNzIiwidW1hX2F1dGhvcml6YXRpb24iXX0sInJlc291cmNlX2FjY2VzcyI6eyJhY2NvdW50Ijp7InJvbGVzIjpbIm1hbmFnZS1hY2NvdW50IiwibWFuYWdlLWFjY291bnQtbGlua3MiLCJ2aWV3LXByb2ZpbGUiXX19LCJzY29wZSI6Im9wZW5pZCBwcm9maWxlIGVtYWlsIG9mZmxpbmVfYWNjZXNzIiwiZW1haWxfdmVyaWZpZWQiOmZhbHNlLCJpZGVudGl0YXMiOiIxMjM0NTY3ODkwMTIzNDUiLCJuYW1lIjoiT25pcmluIiwicHJlZmVycmVkX3VzZXJuYW1lIjoidXNlcmRlbW9zY3MiLCJnaXZlbl9uYW1lIjoiT25pcmluIiwiZmFtaWx5X25hbWUiOiIiLCJlbWFpbCI6Im9vb2tlZWVAZ21haWwuY29tIn0.W42dGuInCLEDk3gO3eSP1iFMoJOrKg4\_TS6j\_M1d-6Cij2vLlnlDaDf5c6NQikn62G4DhoLT-uTH6MIu7scfheWnaLTwlBgCFq19J3tkCtUpm4aMQ-FDh5PTQ0NEthrlWiQBmQC0Jgf6\_hHSLuaO28ksxRoKrOq--LpmQyoGZBvTvJaQ05\_JJW4soGmwusJthGXjywKX3fTtgFxY3g3K-FdVAu6\_qxzPiWOOQeYDdZTOUMn-SF7pqGByJN4bPHDT6v0JUdpMUXn9xXUFQzpOYYWCBzhgzv8RM3-Lets7yV42FiUdlq7uSb-cl7YROhstBqQlKDRFI8p6UoIHDWn1lg",  
									"type": "string"  
								}  
							\]  
						},  
						"method": "POST",  
						"header": \[\],  
						"body": {  
							"mode": "raw",  
							"raw": "{\\"asalData\\":\\"S\\",\\"kodeDokumen\\":\\"30\\"}",  
							"options": {  
								"raw": {  
									"language": "json"  
								}  
							}  
						},  
						"url": {  
							"raw": "https\://nlehub-dev.kemenkeu.go.id/openapi/document",  
							"protocol": "https",  
							"host": \[  
								"nlehub-dev",  
								"kemenkeu",  
								"go",  
								"id"  
							\],  
							"path": \[  
								"openapi",  
								"document"  
							\]  
						}  
					},  
					"response": \[\]  
				}  
			\]  
		},  
		{  
			"name": "OAuth Login",  
			"request": {  
				"method": "POST",  
				"header": \[\],  
				"body": {  
					"mode": "raw",  
					"raw": "{\\"username\\":\\"username\_anda\\",\\"password\\":\\"password\_anda\\"}",  
					"options": {  
						"raw": {  
							"language": "json"  
						}  
					}  
				},  
				"url": {  
					"raw": "https\://nlehub-dev.kemenkeu.go.id/nle-oauth/v1/user/login",  
					"protocol": "https",  
					"host": \[  
						"nlehub-dev",  
						"kemenkeu",  
						"go",  
						"id"  
					\],  
					"path": \[  
						"nle-oauth",  
						"v1",  
						"user",  
						"login"  
					\]  
				}  
			},  
			"response": \[\]  
		}  
	\]  
}